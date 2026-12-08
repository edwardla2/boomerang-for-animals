--!strict
-- Validates throws and decides catches. Throws are accepted only from players
-- in throw mode (ThrowModeService). The client sends only intent
-- (target point + its server-clock throw time); everything else is decided here.
--
-- A boomerang catches only at its target, at the moment it arrives: the
-- animal whose centre is nearest the target, within Aim.HitRadius. Nothing is
-- caught on the way out or back.
--
-- Lag compensation: the throw starts at the client's throw time, clamped to
-- [now - MaxRewindSeconds, now]; the arrival time follows from that.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AnimalPath = require(ReplicatedStorage.Shared.AnimalPath)
local BoomerangPath = require(ReplicatedStorage.Shared.BoomerangPath)
local PlotService = require(script.Parent.PlotService)
local LaneService = require(script.Parent.LaneService)
local ThrowModeService = require(script.Parent.ThrowModeService)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local CatchMath = require(ReplicatedStorage.Shared.CatchMath)
local DataService = require(script.Parent.DataService)
local AnimalService = require(script.Parent.AnimalService)

-- A caught animal waiting for its thrower to finish the reveal (GDD §5).
type PendingReveal = {
	ThrowId: number,
	Flight: Types.Flight,
	Kind: string,
	Roll: Types.CatchRoll,
	InFlightIndex: number,
	Released: boolean,
}

type PlayerState = {
	LastStartTime: number?,
	InFlightUntil: { number },
}

local ThrowService = {}

local MAX_COORD = 1e6
local states: { [Player]: PlayerState } = {}
local resultRemote: RemoteEvent
local flightUpdateRemote: RemoteEvent
local pendingReveals: { [Player]: PendingReveal } = {}
local nextThrowId = 0
local rng = Random.new()

local function isFiniteNumber(n: any): boolean
	return typeof(n) == "number" and n == n and math.abs(n) < math.huge
end

local function isFiniteVector(v: any): boolean
	return typeof(v) == "Vector3"
		and isFiniteNumber(v.X)
		and isFiniteNumber(v.Y)
		and isFiniteNumber(v.Z)
		and math.abs(v.X) < MAX_COORD
		and math.abs(v.Y) < MAX_COORD
		and math.abs(v.Z) < MAX_COORD
end

local function stateFor(player: Player): PlayerState
	local s = states[player]
	if not s then
		s = { LastStartTime = nil, InFlightUntil = {} }
		states[player] = s
	end
	return s
end

local function reject(player: Player, clientThrowId: number, reason: string)
	local result: Types.ThrowResult = {
		Accepted = false,
		ClientThrowId = clientThrowId,
		UserId = player.UserId,
		ThrowId = 0,
		PlotIndex = 0,
		Target = Vector3.zero,
		StartTime = 0,
		RejectReason = reason,
	}
	resultRemote:FireClient(player, result)
end

-- The animal caught when the boomerang reaches its target, if any.
local function findCatchAtTarget(plotIndex: number, flight: Types.Flight): LaneService.AnimalRecord?
	local arrival = flight.StartTime + flight.OutboundTime
	local best: LaneService.AnimalRecord? = nil
	local bestDist = math.huge
	for _, record in LaneService.getAnimals(plotIndex) do
		if AnimalPath.isActive(record.Path, arrival) then
			local a = AnimalPath.positionAt(record.Path, arrival)
			local d = Vector2.new(flight.Target.X - a.X, flight.Target.Z - a.Z).Magnitude
			if d <= Config.Aim.HitRadius and d < bestDist then
				best, bestDist = record, d
			end
		end
	end
	return best
end

local function onThrowRequest(player: Player, clientThrowId: any, targetPoint: any, throwTime: any)
	if not isFiniteNumber(clientThrowId) or not isFiniteVector(targetPoint) or not isFiniteNumber(throwTime) then
		return -- malformed: drop silently
	end
	local id = clientThrowId :: number
	local plotIndex = PlotService.getPlotIndex(player)
	if not plotIndex then
		reject(player, id, "NoPlot")
		return
	end

	if not ThrowModeService.isInThrowMode(player) then
		reject(player, id, "NotInThrowMode")
		return
	end
	if pendingReveals[player] then
		reject(player, id, "Revealing")
		return
	end

	local now = Workspace:GetServerTimeNow()
	local startTime = math.clamp(throwTime :: number, now - Config.Throw.MaxRewindSeconds, now)
	local state = stateFor(player)

	local cooldown = Config.Throw.CooldownSeconds - Config.Throw.CooldownToleranceSeconds
	if state.LastStartTime and startTime - state.LastStartTime < cooldown then
		reject(player, id, "Cooldown")
		return
	end
	for i = #state.InFlightUntil, 1, -1 do
		if state.InFlightUntil[i] <= now then
			table.remove(state.InFlightUntil, i)
		end
	end
	if #state.InFlightUntil >= Config.Throw.MaxInFlightPerPlayer then
		reject(player, id, "InFlight")
		return
	end

	local launch = Layout.launchPoint(plotIndex)
	-- Flight height is ours to decide; only the client's X/Z is used.
	local target = Vector3.new((targetPoint :: Vector3).X, launch.Y, (targetPoint :: Vector3).Z)
	if not Layout.isValidTarget(plotIndex, target) then
		reject(player, id, "BadTarget")
		return
	end
	local flight = BoomerangPath.new(launch, target, startTime)
	local record = findCatchAtTarget(plotIndex, flight)

	nextThrowId += 1
	local throwId = nextThrowId
	local catchInfo: Types.CatchInfo? = nil
	local def = record and AnimalCatalog.get(record.Def.Id)
	if record and def then
		LaneService.claim(record, startTime + flight.OutboundTime)
		flight = BoomerangPath.withCatch(flight, flight.OutboundTime)
		-- Held at the catch point until the thrower closes the reveal (or the timeout).
		flight.FreezeTime = Config.Reveal.HoldMaxSeconds
		local roll = CatchMath.roll(def, rng)
		catchInfo = { AnimalId = record.Id, Kind = record.Def.Id, Elapsed = flight.OutboundTime, Roll = roll }
	end

	local endTime = BoomerangPath.endTime(flight)
	state.LastStartTime = startTime
	-- Lucky Throw counter (SCOPE §6): real throws now; the x5 luck lands in M4.
	local lucky = Config.LuckyThrow
	local progress = player:GetAttribute(lucky.Attribute)
	player:SetAttribute(lucky.Attribute, ((if typeof(progress) == "number" then progress else 0) + 1) % lucky.Every)
	table.insert(state.InFlightUntil, endTime)

	if catchInfo and catchInfo.Roll then
		local pending: PendingReveal = {
			ThrowId = throwId,
			Flight = flight,
			Kind = catchInfo.Kind,
			Roll = catchInfo.Roll,
			InFlightIndex = #state.InFlightUntil,
			Released = false,
		}
		pendingReveals[player] = pending
		task.delay(Config.Reveal.HoldMaxSeconds, function()
			if pendingReveals[player] == pending then
				ThrowService.releaseReveal(player)
			end
		end)
	end

	local result: Types.ThrowResult = {
		Accepted = true,
		ClientThrowId = id,
		ThrowId = throwId,
		UserId = player.UserId,
		PlotIndex = plotIndex,
		Target = target,
		StartTime = startTime,
		Catch = catchInfo,
	}
	resultRemote:FireAllClients(result)
end

-- The thrower closed the reveal: the boomerang returns now and the animal
-- lands in the backpack when it arrives.
function ThrowService.releaseReveal(player: Player)
	local pending = pendingReveals[player]
	if not pending or pending.Released then
		return
	end
	pending.Released = true
	pendingReveals[player] = nil
	local flight = pending.Flight
	local now = Workspace:GetServerTimeNow()
	flight.FreezeTime = math.clamp(
		now - (flight.StartTime + flight.TurnTime),
		Config.Feel.FreezeFrameSeconds,
		Config.Reveal.HoldMaxSeconds
	)
	local endTime = BoomerangPath.endTime(flight)
	local state = states[player]
	if state then
		state.InFlightUntil = { endTime }
	end
	local update: Types.FlightUpdate =
		{ UserId = player.UserId, ThrowId = pending.ThrowId, FreezeTime = flight.FreezeTime }
	flightUpdateRemote:FireAllClients(update)
	task.delay(math.max(0, endTime - now), function()
		if player.Parent then
			AnimalService.addAnimal(player, pending.Kind, pending.Roll.Size, pending.Roll.Mutation)
		end
	end)
end

function ThrowService.init()
	resultRemote = Remotes.event("ThrowResult")
	flightUpdateRemote = Remotes.event("FlightUpdate")
end

function ThrowService.start()
	Remotes.event("ThrowRequest").OnServerEvent:Connect(onThrowRequest)
	Remotes.event("RevealDone").OnServerEvent:Connect(function(player, throwId)
		local pending = pendingReveals[player]
		if pending and pending.ThrowId == throwId then
			ThrowService.releaseReveal(player)
		end
	end)
	-- Leaving mid-reveal still keeps the catch.
	DataService.onRemoving(function(player)
		local pending = pendingReveals[player]
		if pending then
			pendingReveals[player] = nil
			AnimalService.addAnimal(player, pending.Kind, pending.Roll.Size, pending.Roll.Mutation)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		task.defer(function()
			pendingReveals[player] = nil
		end)
	end)
end

return ThrowService
