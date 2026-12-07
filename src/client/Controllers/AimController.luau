--!strict
-- Aim + charge input (mouse and touch). Press and hold anywhere in the game
-- view (not on UI): a target circle appears in your lane, following the
-- pointer's direction, its distance growing from Aim.MinDistance to
-- Aim.MaxDistance over Aim.ChargeSeconds. A charge meter shows above the
-- character and dots trace the start of the flight path. Release to throw.
-- Charging only begins once the throw cooldown is over; releasing before then
-- cancels.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local BoomerangPath = require(ReplicatedStorage.Shared.BoomerangPath)
local ThrowController = require(script.Parent.ThrowController)
local ArmSwing = require(script.Parent.ArmSwing)

type Aiming = {
	Input: InputObject?, -- touch input being tracked (nil = mouse)
	ChargeStart: number?, -- os.clock() when charging began (after cooldown)
	Target: Vector3?,
	SavedCameraType: Enum.CameraType?,
}

local AimController = {}

local localPlayer = Players.LocalPlayer
local aiming: Aiming? = nil

local circle: Part
local dots: { Part } = {}
local meter: BillboardGui
local meterFill: Frame

local function visualPart(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	return p
end

local function buildVisuals(parent: Instance)
	local aim = Config.Aim
	circle =
		visualPart("AimCircle", Vector3.new(aim.CircleThickness, aim.HitRadius * 2, aim.HitRadius * 2), aim.CircleColor)
	circle.Shape = Enum.PartType.Cylinder
	circle.Transparency = aim.CircleTransparency

	for i = 1, aim.PreviewDotCount do
		local dot = visualPart("AimDot", Vector3.one * aim.PreviewDotSize, aim.PreviewDotColor)
		dot.Shape = Enum.PartType.Ball
		dot.Transparency = aim.PreviewDotTransparency
		dots[i] = dot
	end

	meter = Instance.new("BillboardGui")
	meter.Name = "ChargeMeter"
	meter.Size = aim.MeterSize
	meter.StudsOffsetWorldSpace = aim.MeterOffset
	meter.AlwaysOnTop = true
	meter.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = aim.MeterBackColor
	back.BorderSizePixel = 0
	back.Parent = meter
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = back
	meterFill = Instance.new("Frame")
	meterFill.Size = UDim2.fromScale(0, 1)
	meterFill.BackgroundColor3 = aim.MeterFillColor
	meterFill.BorderSizePixel = 0
	meterFill.Parent = back
	local fillCorner = corner:Clone()
	fillCorner.Parent = meterFill
	meter.Parent = parent
end

local function setVisible(visible: boolean, folder: Instance?)
	circle.Parent = if visible then folder else nil
	for _, dot in dots do
		dot.Parent = if visible then folder else nil
	end
	meter.Enabled = visible
end

-- Ground point under the pointer. Mouse uses viewport coordinates
-- (GetMouseLocation); touch positions are in GUI-inset space.
local function pointerGround(state: Aiming): Vector3?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local ray
	if state.Input then
		ray = camera:ScreenPointToRay(state.Input.Position.X, state.Input.Position.Y)
	else
		local m = UserInputService:GetMouseLocation()
		ray = camera:ViewportPointToRay(m.X, m.Y)
	end
	if ray.Direction.Y < -1e-3 then
		local t = (Config.World.GroundY - ray.Origin.Y) / ray.Direction.Y
		return ray.Origin + ray.Direction * t
	end
	-- Pointing at the horizon: use the direction only.
	return ray.Origin + Vector3.new(ray.Direction.X, 0, ray.Direction.Z) * Config.Aim.MaxDistance * 10
end

local function chargeFraction(state: Aiming): number
	if not state.ChargeStart then
		return 0
	end
	return math.clamp((os.clock() - state.ChargeStart) / Config.Aim.ChargeSeconds, 0, 1)
end

local function begin(input: InputObject?)
	if aiming or typeof(localPlayer:GetAttribute("PlotIndex")) ~= "number" then
		return
	end
	local state: Aiming = { Input = input, ChargeStart = nil, Target = nil, SavedCameraType = nil }
	-- Touch: hold the camera still so dragging aims instead of orbiting.
	local camera = Workspace.CurrentCamera
	if input and camera then
		state.SavedCameraType = camera.CameraType
		camera.CameraType = Enum.CameraType.Scriptable
	end
	aiming = state
end

local function finish(throwIt: boolean)
	local state = aiming
	if not state then
		return
	end
	aiming = nil
	setVisible(false, nil)
	local camera = Workspace.CurrentCamera
	if state.SavedCameraType and camera then
		camera.CameraType = state.SavedCameraType
	end
	local thrown = throwIt and state.ChargeStart ~= nil and state.Target ~= nil and ThrowController.throw(state.Target)
	if not thrown then
		ArmSwing.setWindup(localPlayer.Character, 0)
	end
end

local function update(folder: Instance)
	local state = aiming
	if not state then
		return
	end
	local plotIndex = localPlayer:GetAttribute("PlotIndex")
	if typeof(plotIndex) ~= "number" then
		finish(false)
		return
	end
	if not state.ChargeStart and ThrowController.cooldownRemaining() <= 0 then
		state.ChargeStart = os.clock()
	end
	local aim = Config.Aim
	local charge = chargeFraction(state)
	local ground = pointerGround(state)
	if ground then
		local distance = aim.MinDistance + (aim.MaxDistance - aim.MinDistance) * charge
		state.Target = Layout.aimTarget(plotIndex, ground, distance)
	end
	local target = state.Target
	if not target then
		return
	end

	setVisible(true, folder)
	local full = charge >= 1
	circle.Color = if full then aim.CircleFullColor else aim.CircleColor
	circle.CFrame = CFrame.new(target.X, Config.World.GroundY + aim.CircleThickness / 2, target.Z)
		* CFrame.Angles(0, 0, math.pi / 2)

	local preview = BoomerangPath.new(Layout.launchPoint(plotIndex), target, 0)
	for i, dot in dots do
		dot.CFrame = CFrame.new(BoomerangPath.outboundPointAtAlpha(preview, aim.PreviewFraction * i / #dots))
	end

	local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
	meter.Adornee = if root and root:IsA("BasePart") then root else nil
	meterFill.Size = UDim2.fromScale(if state.ChargeStart then charge else 1, 1)
	meterFill.BackgroundColor3 = if not state.ChargeStart
		then aim.MeterCooldownColor
		elseif full then aim.MeterFullColor
		else aim.MeterFillColor

	ArmSwing.setWindup(localPlayer.Character, charge)
end

function AimController.start()
	local folder = Instance.new("Folder")
	folder.Name = "AimVisuals"
	folder.Parent = Workspace
	buildVisuals(folder) -- meter is a world BillboardGui adorned to the character
	setVisible(false, nil)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			begin(nil)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			begin(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local state = aiming
		if not state then
			return
		end
		local isMouseRelease = input.UserInputType == Enum.UserInputType.MouseButton1 and state.Input == nil
		if isMouseRelease or input == state.Input then
			finish(true)
		end
	end)
	localPlayer.CharacterRemoving:Connect(function()
		finish(false)
	end)
	RunService.RenderStepped:Connect(function()
		update(folder)
	end)
end

return AimController
