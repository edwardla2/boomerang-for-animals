--!strict
-- Boomerang flights. throw(target) predicts the local player's flight at once
-- and asks the server; the server's ThrowResult then decides whether it comes
-- back carrying an animal. Other players' accepted throws are drawn from the
-- same result data. Input lives in AimController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BoomerangPath = require(ReplicatedStorage.Shared.BoomerangPath)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local BoomerangBuilder = require(ReplicatedStorage.Shared.BoomerangBuilder)
local AnimalRenderer = require(script.Parent.AnimalRenderer)
local ThrowPose = require(script.Parent.ThrowPose)
local CatchFX = require(script.Parent.CatchFX)
local RevealController = require(script.Parent.RevealController)
local AnimalLook = require(ReplicatedStorage.Shared.AnimalLook)

type Throw = {
	Flight: Types.Flight,
	Thrower: Player?,
	Model: Model,
	TrailCarrier: BasePart,
	Catch: Types.CatchInfo?,
	Carried: Model?,
	CarriedDef: Types.AnimalDef?,
	CarriedRotation: CFrame,
	GrabClock: number, -- os.clock() of the grab, for the catch pop
	ThrowId: number?,
	-- Own catch: the outbound flight is slowed on this screen for the reveal (GDD §5).
	CineStart: number?, -- os.clock() the slow-down began
	CineFrom: number?, -- real outbound elapsed at that moment
	CineHit: boolean?,
}

local ThrowController = {}

local localPlayer = Players.LocalPlayer
local throws: { Throw } = {}
local pending: { [number]: Throw } = {}
local nextClientThrowId = 0
local lastLocalThrowTime = -math.huge
local container: Folder
local requestRemote: RemoteEvent

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function visualPart(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- The thrower's boomerang look. Everyone has the starter until the shop (M2)
-- sets an "EquippedBoomerang" attribute.
local function lookFor(player: Player?): Types.BoomerangLook
	local id = player and player:GetAttribute("EquippedBoomerang")
	return BoomerangBuilder.lookFor(if typeof(id) == "string" then id else Config.StarterBoomerang)
end

-- How far the banked, spinning boomerang reaches below its centre.
local boomerangHalfHeight = BoomerangBuilder.radius() * math.sin(math.rad(Config.Feel.BoomerangTiltDegrees))

-- Non-spinning invisible part carrying the light trail, so the ribbon stays flat.
local function buildTrailCarrier(look: Types.BoomerangLook): BasePart
	local feel = Config.Feel
	local carrier = visualPart("TrailCarrier", Vector3.one * 0.2, Color3.new(1, 1, 1))
	carrier.Transparency = 1
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, feel.TrailWidth / 2, 0)
	a0.Parent = carrier
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -feel.TrailWidth / 2, 0)
	a1.Parent = carrier
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = feel.TrailLifetime
	trail.Color = ColorSequence.new(look.TrailColor)
	trail.Transparency = NumberSequence.new(feel.TrailStartTransparency, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.LightEmission = feel.TrailLightEmission
	trail.Brightness = look.TrailBrightness
	trail.FaceCamera = true
	trail.Parent = carrier
	return carrier
end

local function handPosition(player: Player?): Vector3?
	local character = player and player.Character
	if not character then
		return nil
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		return hand.Position
	end
	return nil
end

local function startThrow(flight: Types.Flight, thrower: Player?, catch: Types.CatchInfo?): Throw
	local look = lookFor(thrower)
	local model = BoomerangBuilder.build(look)
	model.Parent = container
	local carrier = buildTrailCarrier(look)
	carrier.Parent = container
	local throw: Throw = {
		Flight = flight,
		Thrower = thrower,
		Model = model,
		TrailCarrier = carrier,
		Catch = catch,
		Carried = nil,
		CarriedDef = nil,
		CarriedRotation = CFrame.identity,
		GrabClock = 0,
	}
	table.insert(throws, throw)
	ThrowPose.release(thrower and thrower.Character)
	return throw
end

-- Boomerang in the hand of each player in throw mode, hidden while one of
-- theirs is out.
local held: { [Player]: Model } = {}

local function inFlightFor(player: Player): boolean
	for _, throw in throws do
		if throw.Thrower == player then
			return true
		end
	end
	return false
end

local function updateHeld()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local hand = character and character:FindFirstChild("RightHand")
		local show = player:GetAttribute("InThrowMode") == true
			and hand ~= nil
			and hand:IsA("BasePart")
			and not inFlightFor(player)
		local model = held[player]
		if show and hand and hand:IsA("BasePart") then
			local m = model or BoomerangBuilder.build(lookFor(player), "HeldBoomerang")
			held[player] = m
			m:PivotTo(hand.CFrame * Config.Feel.HeldGrip)
			m.Parent = container
		elseif model then
			model.Parent = nil
		end
	end
	for player, model in held do
		if not player.Parent then
			model:Destroy()
			held[player] = nil
		end
	end
end

local function destroyThrow(throw: Throw)
	throw.Model:Destroy()
	throw.TrailCarrier:Destroy()
	if throw.Carried then
		throw.Carried:Destroy()
	end
	local index = table.find(throws, throw)
	if index then
		table.remove(throws, index)
	end
end

local function flightFromResult(result: Types.ThrowResult): Types.Flight
	local flight = BoomerangPath.new(Layout.launchPoint(result.PlotIndex), result.Target, result.StartTime)
	if result.Catch then
		flight = BoomerangPath.withCatch(flight, result.Catch.Elapsed)
	end
	return flight
end

local function ownInFlightCount(): number
	local n = 0
	for _, throw in throws do
		if throw.Thrower == localPlayer then
			n += 1
		end
	end
	return n
end

-- Seconds until the local player may throw again (0 = ready).
function ThrowController.cooldownRemaining(): number
	if RevealController.isActive() then
		return 1
	end
	local cooldown = math.max(0, lastLocalThrowTime + Config.Throw.CooldownSeconds - serverNow())
	if ownInFlightCount() >= Config.Throw.MaxInFlightPerPlayer then
		return math.max(cooldown, 1e-3)
	end
	return cooldown
end

-- Throw at `target` (from Layout.aimTarget). Returns false if not allowed yet.
function ThrowController.throw(target: Vector3): boolean
	local plotIndex = localPlayer:GetAttribute("PlotIndex")
	if typeof(plotIndex) ~= "number" or ThrowController.cooldownRemaining() > 0 then
		return false
	end
	local now = serverNow()
	lastLocalThrowTime = now
	nextClientThrowId += 1
	local flight = BoomerangPath.new(Layout.launchPoint(plotIndex), target, now)
	local throw = startThrow(flight, localPlayer, nil)
	pending[nextClientThrowId] = throw
	CatchFX.release()
	CatchFX.follow(function()
		return if throw.Model.Parent then throw.Model:GetPivot().Position else nil
	end, function()
		return serverNow() - throw.Flight.StartTime >= throw.Flight.TurnTime + throw.Flight.FreezeTime
	end)
	requestRemote:FireServer(nextClientThrowId, target, now)
	return true
end

local function onResult(result: Types.ThrowResult)
	if result.UserId == localPlayer.UserId then
		local throw = pending[result.ClientThrowId]
		pending[result.ClientThrowId] = nil
		if Config.Debug.LogThrows then
			print(
				string.format(
					"[Throw] #%d %s target=%s catch=%s",
					result.ClientThrowId,
					if result.Accepted then "accepted" else "rejected:" .. tostring(result.RejectReason),
					tostring(result.Target),
					if result.Catch then result.Catch.Kind .. string.format(" @%.2fs", result.Catch.Elapsed) else "none"
				)
			)
		end
		if not throw then
			return
		end
		if not result.Accepted then
			destroyThrow(throw)
			return
		end
		-- Adopt the server's timeline (same as the prediction unless the rewind was clamped).
		throw.Flight = flightFromResult(result)
		throw.Catch = result.Catch
		throw.ThrowId = result.ThrowId
		local catch = result.Catch
		if catch and catch.Roll then
			-- Slow the rest of the outbound flight down to the reveal pacing's flight time on this screen.
			throw.CineStart = os.clock()
			throw.CineFrom = math.clamp(serverNow() - throw.Flight.StartTime, 0, throw.Flight.TurnTime)
			CatchFX.stopFollow()
			local frozen = AnimalRenderer.take(catch.AnimalId)
			RevealController.begin(result, throw.Model, frozen)
		end
		return
	end
	if result.Accepted then
		local throw = startThrow(flightFromResult(result), Players:GetPlayerByUserId(result.UserId), result.Catch)
		throw.ThrowId = result.ThrowId
		if result.Catch then
			-- The caught animal leaves the field at once; it rides home after the reveal.
			local model = AnimalRenderer.take(result.Catch.AnimalId)
			if model then
				model:Destroy()
			end
		end
	end
end

local function onFlightUpdate(update: Types.FlightUpdate)
	for _, throw in throws do
		if throw.ThrowId == update.ThrowId and throw.Thrower and throw.Thrower.UserId == update.UserId then
			throw.Flight.FreezeTime = update.FreezeTime
		end
	end
end

local function grabAnimal(throw: Throw, catch: Types.CatchInfo)
	local def = AnimalCatalog.get(catch.Kind)
	if not def then
		return
	end
	local roll = catch.Roll
	local model = if roll then AnimalLook.build(def, roll.Size, roll.Mutation) else AnimalRenderer.buildModel(def)
	throw.CarriedRotation = model:GetPivot().Rotation
	throw.Carried = model
	throw.CarriedDef = def
	throw.GrabClock = os.clock()
	model.Parent = container
	if throw.Thrower == localPlayer and not roll then
		CatchFX.catch(throw.Flight.TurnPoint)
	end
end

local function render()
	updateHeld()
	local now = serverNow()
	local feel = Config.Feel
	for i = #throws, 1, -1 do
		local throw = throws[i]
		local flight = throw.Flight
		local elapsed = now - flight.StartTime
		local hand = handPosition(throw.Thrower)
		local pos, phase = BoomerangPath.positionAt(flight, now, hand)
		local cineStart, cineFrom = throw.CineStart, throw.CineFrom
		if cineStart and cineFrom and not throw.CineHit then
			-- Own catch: slowed outbound on this screen, then hover until the reveal ends.
			local rate = (flight.TurnTime - cineFrom) / RevealController.flightSeconds()
			local e = cineFrom + (os.clock() - cineStart) * rate
			if e >= flight.TurnTime then
				throw.CineHit = true
				RevealController.hit(flight.TurnPoint)
			else
				pos, phase = BoomerangPath.outboundPointAt(flight, e), "Outbound"
			end
		end
		if throw.CineStart and phase == "Outbound" and elapsed >= flight.TurnTime then
			pos = if throw.CineHit then flight.TurnPoint else pos
		end
		if phase == "Done" then
			if throw.Thrower == localPlayer and throw.Carried then
				-- Our catch is home: flash in the hand, and the reveal camera settles.
				CatchFX.land(pos)
				RevealController.landed()
			end
			destroyThrow(throw)
			continue
		end
		if hand and elapsed < feel.HandBlendSeconds then
			pos = hand:Lerp(pos, math.clamp(elapsed / feel.HandBlendSeconds, 0, 1))
		end
		local spin = elapsed * feel.SpinRevolutionsPerSecond * 2 * math.pi
		throw.Model:PivotTo(
			CFrame.new(pos) * CFrame.Angles(math.rad(feel.BoomerangTiltDegrees), 0, 0) * CFrame.Angles(0, spin, 0)
		)
		throw.TrailCarrier.CFrame = CFrame.new(pos)

		local catch = throw.Catch
		-- Held boomerangs (catch reveal) pick the animal up when they start home.
		local grabAt = if catch and catch.Roll then flight.TurnTime + flight.FreezeTime else flight.TurnTime
		if catch and not throw.Carried and elapsed >= grabAt then
			grabAnimal(throw, catch)
		end
		local carried, def = throw.Carried, throw.CarriedDef
		if carried and def then
			local minY = Config.World.GroundY + def.Size.Y / 2 + feel.CarryMinClearance
			local y = math.max(pos.Y - boomerangHalfHeight - feel.CarryHangOffset - def.Size.Y / 2, minY)
			carried:PivotTo(CFrame.new(pos.X, y, pos.Z) * throw.CarriedRotation)
			local popT = (os.clock() - throw.GrabClock) / feel.CatchPopSeconds
			if popT < 1 then
				carried:ScaleTo(1 + (feel.CatchPopScale - 1) * math.sin(math.pi * popT))
			elseif carried:GetScale() ~= 1 then
				carried:ScaleTo(1)
			end
		end
	end
end

function ThrowController.start()
	local f = Instance.new("Folder")
	f.Name = "ClientThrows"
	f.Parent = Workspace
	container = f

	requestRemote = Remotes.event("ThrowRequest")
	Remotes.event("ThrowResult").OnClientEvent:Connect(onResult)
	Remotes.event("FlightUpdate").OnClientEvent:Connect(onFlightUpdate)
	RunService.RenderStepped:Connect(render)
end

return ThrowController
