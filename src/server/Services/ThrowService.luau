--!strict
-- Validates throws and decides catches. The client sends only intent
-- (aim point + its server-clock throw time); everything else is decided here.
--
-- Lag compensation: the throw starts at the client's throw time, clamped to
-- [now - MaxRewindSeconds, now], and hits are evaluated on the deterministic
-- animal and boomerang paths at that timeline.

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

type PlayerState = {
	LastStartTime: number?,
	InFlightUntil: { number },
}

local ThrowService = {}

local MAX_COORD = 1e6
local states: { [Player]: PlayerState } = {}
local resultRemote: RemoteEvent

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
		PlotIndex = 0,
		Target = Vector3.zero,
		StartTime = 0,
		RejectReason = reason,
	}
	resultRemote:FireClient(player, result)
end

-- Walk the outbound leg in time order; the first animal within reach wins
-- (nearest one if several overlap at the same sample).
local function findCatch(plotIndex: number, flight: Types.Flight): (LaneService.AnimalRecord?, number)
	local animals = LaneService.getAnimals(plotIndex)
	if #animals == 0 then
		return nil, 0
	end
	local step = Config.Throw.HitSampleStep
	local e = 0
	while true do
		local b = BoomerangPath.outboundPointAt(flight, e)
		local t = flight.StartTime + e
		local best: LaneService.AnimalRecord? = nil
		local bestDist = math.huge
		for _, record in animals do
			if AnimalPath.isActive(record.Path, t) then
				local a = AnimalPath.positionAt(record.Path, t)
				local d = Vector2.new(b.X - a.X, b.Z - a.Z).Magnitude
				if d <= Config.Throw.HitRadius + record.Radius and d < bestDist then
					best, bestDist = record, d
				end
			end
		end
		if best then
			return best, e
		end
		if e >= flight.OutboundTime then
			return nil, 0
		end
		e = math.min(e + step, flight.OutboundTime)
	end
end

local function onThrowRequest(player: Player, clientThrowId: any, aimPoint: any, throwTime: any)
	if not isFiniteNumber(clientThrowId) or not isFiniteVector(aimPoint) or not isFiniteNumber(throwTime) then
		return -- malformed: drop silently
	end
	local id = clientThrowId :: number
	local plotIndex = PlotService.getPlotIndex(player)
	if not plotIndex then
		reject(player, id, "NoPlot")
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

	local target = Layout.clampAim(plotIndex, aimPoint :: Vector3)
	local flight = BoomerangPath.new(Layout.launchPoint(plotIndex), target, startTime)
	local record, catchElapsed = findCatch(plotIndex, flight)

	local catchInfo: Types.CatchInfo? = nil
	if record then
		LaneService.claim(record, startTime + catchElapsed)
		flight = BoomerangPath.withCatch(flight, catchElapsed)
		catchInfo = { AnimalId = record.Id, Kind = record.Def.Id, Elapsed = catchElapsed }
	end

	local endTime = BoomerangPath.endTime(flight)
	state.LastStartTime = startTime
	table.insert(state.InFlightUntil, endTime)

	if catchInfo then
		-- Milestone 1 has no inventory; count catches for this session when the boomerang lands.
		task.delay(math.max(0, endTime - now), function()
			if player.Parent then
				local count = player:GetAttribute("SessionCatches")
				player:SetAttribute("SessionCatches", (if typeof(count) == "number" then count else 0) + 1)
			end
		end)
	end

	local result: Types.ThrowResult = {
		Accepted = true,
		ClientThrowId = id,
		UserId = player.UserId,
		PlotIndex = plotIndex,
		Target = target,
		StartTime = startTime,
		Catch = catchInfo,
	}
	resultRemote:FireAllClients(result)
end

function ThrowService.init()
	resultRemote = Remotes.event("ThrowResult")
end

function ThrowService.start()
	Remotes.event("ThrowRequest").OnServerEvent:Connect(onThrowRequest)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return ThrowService
