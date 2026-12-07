--!strict
-- Hold-to-aim + timing meter (mouse and touch). Press and hold anywhere in the
-- game view (not on UI): a target circle appears in your field, following the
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

type Aiming = {
	Input: InputObject?, -- touch input being tracked (nil = mouse)
	MeterStart: number?, -- os.clock() when the meter began (after cooldown)
	Target: Vector3?,
	SavedCameraType: Enum.CameraType?,
}

type MeterUi = {
	Gui: ScreenGui,
	Fill: Frame,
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

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function outline(parent: Instance, thickness: number, mode: Enum.ApplyStrokeMode)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.UI.OutlineColor
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = mode
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = parent
end

-- Big chunky vertical bar in the upper-left of the screen, label on top.
local function buildMeter(): MeterUi
	local m = Config.Meter
	local gui = Instance.new("ScreenGui")
	gui.Name = "TimingMeter"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.Position = UDim2.new(0, m.LeftOffset, m.TopScale, m.LabelHeight + m.OutlineThickness + 4)
	holder.Size = UDim2.new(0, m.Width, m.HeightScale, 0)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(m.Width, m.MinHeight)
	limit.MaxSize = Vector2.new(m.Width, m.MaxHeight)
	limit.Parent = holder

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = m.BackColor
	bar.BorderSizePixel = 0
	bar.Parent = holder
	corner(bar, m.CornerRadius)
	outline(bar, m.OutlineThickness, Enum.ApplyStrokeMode.Border)

	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.fromOffset(m.Padding, m.Padding)
	inner.Size = UDim2.new(1, -2 * m.Padding, 1, -2 * m.Padding)
	inner.BackgroundTransparency = 1
	inner.Parent = bar

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0)
	fill.BorderSizePixel = 0
	fill.Parent = inner
	corner(fill, m.CornerRadius - m.Padding)

	local marker = Instance.new("Frame")
	marker.Name = "Marker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.new(1, 2 * (m.Padding + m.MarkerOverhang), 0, m.MarkerHeight)
	marker.BackgroundColor3 = m.MarkerColor
	marker.BorderSizePixel = 0
	marker.ZIndex = 2
	marker.Parent = inner
	corner(marker, m.MarkerHeight // 2)
	outline(marker, m.OutlineThickness * 0.6, Enum.ApplyStrokeMode.Border)

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 0, -(m.OutlineThickness + 4))
	label.Size = UDim2.new(2, 0, 0, m.LabelHeight)
	label.BackgroundTransparency = 1
	label.Text = m.LabelText
	label.Font = Config.UI.HeadingFont
	label.TextScaled = true
	label.TextColor3 = Config.UI.TextColor
	label.Parent = holder
	outline(label, Config.UI.TextStrokeThickness, Enum.ApplyStrokeMode.Contextual)

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	return { Gui = gui, Fill = fill, Marker = marker }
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

-- Fill colour for a meter value: bottom -> mid -> top stops.
local function meterColor(value: number): Color3
	local m = Config.Meter
	if value < 0.5 then
		return m.FillBottomColor:Lerp(m.FillMidColor, value * 2)
	end
	return m.FillMidColor:Lerp(m.FillTopColor, value * 2 - 1)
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
	if aiming or typeof(localPlayer:GetAttribute("PlotIndex")) ~= "number" then
		return
	end
	local state: Aiming = { Input = input, MeterStart = nil, Target = nil, SavedCameraType = nil }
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
	AnimalRenderer.setFocus(nil)
	local camera = Workspace.CurrentCamera
	if state.SavedCameraType and camera then
		camera.CameraType = state.SavedCameraType
	end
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
	if typeof(plotIndex) ~= "number" then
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
	local color = if ready then meterColor(value) else Config.Meter.CooldownColor
	circle.Color = color
	circle.CFrame = CFrame.new(target.X, Config.World.GroundY + aim.CircleThickness / 2, target.Z)
		* CFrame.Angles(0, 0, math.pi / 2)

	local preview = BoomerangPath.new(Layout.launchPoint(plotIndex), target, 0)
	for i, dot in dots do
		dot.CFrame = CFrame.new(BoomerangPath.outboundPointAtAlpha(preview, aim.PreviewFraction * i / #dots))
	end

	meterUi.Fill.Size = UDim2.fromScale(1, if ready then value else 1)
	meterUi.Fill.BackgroundColor3 = color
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
