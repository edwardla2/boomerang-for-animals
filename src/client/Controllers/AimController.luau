--!strict
-- Hold-to-aim + timing meter (mouse and touch), only in throw mode
-- (ThrowModeController). Press and hold anywhere in the game view (not on UI): a target circle appears in your field, following the
-- pointer's direction. While you hold, a timing meter on the left of the screen
-- bounces 0 -> max -> 0 -> max (Config.Aim.SweepSeconds per sweep) and the
-- circle slides in and out along the aim in sync. Release throws at the
-- meter's current distance. The meter starts once the throw cooldown is over;
-- releasing before then cancels.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local BoomerangPath = require(ReplicatedStorage.Shared.BoomerangPath)
local ThrowController = require(script.Parent.ThrowController)
local AnimalRenderer = require(script.Parent.AnimalRenderer)
local ThrowModeController = require(script.Parent.ThrowModeController)
local ThrowPose = require(script.Parent.ThrowPose)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)
local Icons = require(script.Parent.Parent.UI.Icons)

type Aiming = {
	Input: InputObject?, -- touch input being tracked (nil = mouse)
	MeterStart: number?, -- os.clock() when the meter began (after cooldown)
	Target: Vector3?,
}

type MeterUi = {
	Gui: ScreenGui,
	Bar: UIStyle.Bar,
	Marker: Frame,
}

local AimController = {}

local localPlayer = Players.LocalPlayer
local aiming: Aiming? = nil

local circle: Part
local dots: { Part } = {}
local meterUi: MeterUi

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

-- Big chunky vertical timing bar on the left of the screen (UIStyle bar), with
-- a small drawn boomerang icon above it (no text).
local function buildMeter(): MeterUi
	local m = Config.Meter
	local gui = Instance.new("ScreenGui")
	gui.Name = "TimingMeter"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false

	local bar = UIStyle.bar("", true)
	bar.Label.Visible = false
	local track = bar.Track
	track.Name = "Meter"
	track.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.Parent = track

	local icon = Icons.make("Boomerang")
	icon.AnchorPoint = Vector2.new(0.5, 1)
	icon.Parent = gui

	local marker = Instance.new("Frame")
	-- Pixel sizes follow the screen scale (small phones); the height stays a
	-- fraction of the screen so the bar keeps its travel.
	UIStyle.onScreenScale(function(k)
		local width = m.Width * k
		track.Position = UDim2.new(0, m.LeftOffset * k, m.TopScale, 0)
		track.Size = UDim2.new(0, width, m.HeightScale, 0)
		limit.MinSize = Vector2.new(width, m.MinHeight * k)
		limit.MaxSize = Vector2.new(width, m.MaxHeight)
		icon.Position = UDim2.new(0, (m.LeftOffset + m.Width / 2) * k, m.TopScale, -m.IconGap * k)
		icon.Size = UDim2.fromOffset(m.IconSize * k, m.IconSize * k)
		marker.Size = UDim2.new(1, 2 * m.MarkerOverhang * k, 0, m.MarkerHeight * k)
	end)

	marker.Name = "Marker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.BackgroundColor3 = m.MarkerColor
	marker.BorderSizePixel = 0
	marker.ZIndex = 4
	marker.Parent = bar.Fill.Parent
	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(0.5, 0)
	markerCorner.Parent = marker
	local markerStroke = Instance.new("UIStroke")
	markerStroke.Color = Config.UIStyle.OutlineColor
	markerStroke.Thickness = Config.UIStyle.Bar.StrokeThickness * 0.75
	markerStroke.Parent = marker

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	return { Gui = gui, Bar = bar, Marker = marker }
end

local function buildVisuals()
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
	meterUi = buildMeter()
end

local function setVisible(visible: boolean, folder: Instance?)
	circle.Parent = if visible then folder else nil
	for _, dot in dots do
		dot.Parent = if visible then folder else nil
	end
	meterUi.Gui.Enabled = visible
end

-- Meter value 0..1 at `elapsed` seconds: ping-pongs 0 -> 1 -> 0 -> 1 ...
function AimController.meterValue(elapsed: number): number
	local aim = Config.Aim
	local phase = math.max(elapsed, 0) / aim.SweepSeconds
	if aim.SweepShape == "Sine" then
		return (1 - math.cos(math.pi * phase)) / 2
	end
	return 1 - math.abs(phase % 2 - 1)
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

local function begin(input: InputObject?)
	if aiming or typeof(localPlayer:GetAttribute("PlotIndex")) ~= "number" or not ThrowModeController.canAim() then
		return
	end
	-- The throw-mode camera is scripted, so dragging aims instead of orbiting.
	aiming = { Input = input, MeterStart = nil, Target = nil }
	ThrowPose.setWindUp(true)
end

local function finish(throwIt: boolean)
	local state = aiming
	if not state then
		return
	end
	aiming = nil
	ThrowPose.setWindUp(false)
	setVisible(false, nil)
	AnimalRenderer.setFocus(nil)
	if throwIt and state.MeterStart ~= nil and state.Target ~= nil then
		ThrowController.throw(state.Target)
	end
end

local function update(folder: Instance)
	local state = aiming
	if not state then
		return
	end
	local plotIndex = localPlayer:GetAttribute("PlotIndex")
	if typeof(plotIndex) ~= "number" or not ThrowModeController.canAim() then
		finish(false)
		return
	end
	if not state.MeterStart and ThrowController.cooldownRemaining() <= 0 then
		state.MeterStart = os.clock()
	end
	local aim = Config.Aim
	local value = if state.MeterStart then AimController.meterValue(os.clock() - state.MeterStart) else 0
	local ground = pointerGround(state)
	if ground then
		local distance = aim.MinDistance + (aim.MaxDistance - aim.MinDistance) * value
		state.Target = Layout.aimTarget(plotIndex, ground, distance)
	end
	local target = state.Target
	if not target then
		return
	end

	setVisible(true, folder)
	AnimalRenderer.setFocus(target)
	local ready = state.MeterStart ~= nil
	circle.Color = if ready then UIStyle.barColor(value) else Config.UIStyle.Bar.CooldownColor
	circle.CFrame = CFrame.new(target.X, Config.World.GroundY + aim.CircleThickness / 2, target.Z)
		* CFrame.Angles(0, 0, math.pi / 2)

	local preview = BoomerangPath.new(Layout.launchPoint(plotIndex), target, 0)
	for i, dot in dots do
		dot.CFrame = CFrame.new(BoomerangPath.outboundPointAtAlpha(preview, aim.PreviewFraction * i / #dots))
	end

	if ready then
		UIStyle.setBar(meterUi.Bar, value)
	else
		UIStyle.setBar(meterUi.Bar, 1, Config.UIStyle.Bar.CooldownColor)
	end
	meterUi.Marker.Visible = ready
	meterUi.Marker.Position = UDim2.fromScale(0.5, 1 - value)
end

function AimController.start()
	local folder = Instance.new("Folder")
	folder.Name = "AimVisuals"
	folder.Parent = Workspace
	buildVisuals()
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
