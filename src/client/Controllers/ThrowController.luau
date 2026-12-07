--!strict
-- Throw input and boomerang visuals.
-- Click (mouse) or tap (touch) a spot in your lane: the boomerang leaves
-- immediately along the shared path (prediction), the server's ThrowResult
-- then decides whether and when it grabs an animal. Other players' accepted
-- throws are drawn from the same result data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BoomerangPath = require(ReplicatedStorage.Shared.BoomerangPath)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local AnimalRenderer = require(script.Parent.AnimalRenderer)

type Throw = {
	Flight: Types.Flight,
	Thrower: Player?,
	Model: Model,
	Catch: Types.CatchInfo?,
	Carried: Model?,
	CarriedDef: Types.AnimalDef?,
	CarriedRotation: CFrame,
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

local function buildBoomerang(): Model
	local feel = Config.Feel
	local model = Instance.new("Model")
	model.Name = "Boomerang"
	local root: Part? = nil
	for _, sign in { -1, 1 } do
		local arm = Instance.new("Part")
		arm.Name = "Arm"
		arm.Size = feel.BoomerangSize
		arm.Color = feel.BoomerangColor
		arm.Material = Enum.Material.Wood
		arm.Anchored = true
		arm.CanCollide = false
		arm.CanQuery = false
		arm.CanTouch = false
		arm.CastShadow = true
		-- Two arms meeting at the elbow in a V, centred on the model pivot.
		arm.CFrame = CFrame.Angles(0, sign * math.rad(35), 0) * CFrame.new(sign * feel.BoomerangSize.X / 2, 0, 0)
		arm.Parent = model
		root = root or arm
	end
	model.PrimaryPart = root
	model.WorldPivot = CFrame.identity
	return model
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
	local model = buildBoomerang()
	model.Parent = container
	local throw: Throw = {
		Flight = flight,
		Thrower = thrower,
		Model = model,
		Catch = catch,
		Carried = nil,
		CarriedDef = nil,
		CarriedRotation = CFrame.identity,
	}
	table.insert(throws, throw)
	return throw
end

local function destroyThrow(throw: Throw)
	throw.Model:Destroy()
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

-- Point on the lane ground plane under a screen position.
-- `inViewport` = position already includes the top-bar inset (GetMouseLocation);
-- otherwise it is GUI-inset space (touch positions).
local function aimFromScreen(position: Vector2, inViewport: boolean): Vector3?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local ray = if inViewport
		then camera:ViewportPointToRay(position.X, position.Y)
		else camera:ScreenPointToRay(position.X, position.Y)
	if ray.Direction.Y >= -1e-3 then
		return nil
	end
	local t = (Config.World.GroundY - ray.Origin.Y) / ray.Direction.Y
	return ray.Origin + ray.Direction * t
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

function ThrowController.tryThrow(screenPosition: Vector2, inViewport: boolean)
	local plotIndex = localPlayer:GetAttribute("PlotIndex")
	if typeof(plotIndex) ~= "number" then
		return
	end
	local aim = aimFromScreen(screenPosition, inViewport)
	if not aim then
		return
	end
	local now = serverNow()
	if now - lastLocalThrowTime < Config.Throw.CooldownSeconds then
		return
	end
	if ownInFlightCount() >= Config.Throw.MaxInFlightPerPlayer then
		return
	end
	lastLocalThrowTime = now
	nextClientThrowId += 1

	-- Predict: same clamp and path the server will use.
	local target = Layout.clampAim(plotIndex, aim)
	local flight = BoomerangPath.new(Layout.launchPoint(plotIndex), target, now)
	pending[nextClientThrowId] = startThrow(flight, localPlayer, nil)
	requestRemote:FireServer(nextClientThrowId, aim, now)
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
		return
	end
	if result.Accepted then
		startThrow(flightFromResult(result), Players:GetPlayerByUserId(result.UserId), result.Catch)
	end
end

local function grabAnimal(throw: Throw, catch: Types.CatchInfo)
	local def = AnimalCatalog.get(catch.Kind)
	if not def then
		return
	end
	local model = AnimalRenderer.take(catch.AnimalId) or AnimalRenderer.buildModel(def)
	throw.CarriedRotation = model:GetPivot().Rotation
	throw.Carried = model
	throw.CarriedDef = def
	model.Parent = container
end

local function render()
	local now = serverNow()
	local feel = Config.Feel
	for i = #throws, 1, -1 do
		local throw = throws[i]
		local flight = throw.Flight
		local elapsed = now - flight.StartTime
		local hand = handPosition(throw.Thrower)
		local pos, phase = BoomerangPath.positionAt(flight, now, hand)
		if phase == "Done" then
			destroyThrow(throw)
			continue
		end
		if hand and elapsed < feel.HandBlendSeconds then
			pos = hand:Lerp(pos, math.clamp(elapsed / feel.HandBlendSeconds, 0, 1))
		end
		local spin = elapsed * feel.SpinRevolutionsPerSecond * 2 * math.pi
		throw.Model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, spin, 0))

		local catch = throw.Catch
		if catch and not throw.Carried and elapsed >= flight.TurnTime then
			grabAnimal(throw, catch)
		end
		local carried, def = throw.Carried, throw.CarriedDef
		if carried and def then
			local minY = Config.World.GroundY + def.Size.Y / 2 + feel.CarryMinClearance
			local y = math.max(pos.Y - feel.CarryHangOffset - def.Size.Y / 2, minY)
			carried:PivotTo(CFrame.new(pos.X, y, pos.Z) * throw.CarriedRotation)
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

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			ThrowController.tryThrow(UserInputService:GetMouseLocation(), true)
		end
	end)
	-- Taps only (not camera drags), and not on UI.
	UserInputService.TouchTapInWorld:Connect(function(position, processedByUI)
		if not processedByUI then
			ThrowController.tryThrow(position, false)
		end
	end)

	RunService.RenderStepped:Connect(render)
end

return ThrowController
