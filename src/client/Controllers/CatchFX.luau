--!strict
-- Local-only catch juice for your own throws:
--   follow(): on release the camera leans toward the boomerang on its way out,
--             then eases back once it turns around.
--   catch():  screen flash, speed lines bursting from the catch point, camera kick.
-- The freeze-frame itself is part of the shared flight timeline (BoomerangPath).
-- Camera offsets are applied after the default camera updates and removed
-- before its next update, so the camera module never sees them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

type Follow = {
	GetPosition: () -> Vector3?, -- nil = boomerang gone
	IsReturning: () -> boolean,
	Start: number,
	ReturnStart: number?,
}

type SpeedLine = {
	Frame: Frame,
	Angle: number,
}

local CatchFX = {}

local follow: Follow? = nil
local kickStart = -math.huge
local kickMagnitude = 0
local kickDuration = 1
local baseCFrame: CFrame? = nil -- camera before our offset, restored next frame

local gui: ScreenGui
local flash: Frame
local lines: { SpeedLine } = {}
local burstStart = -math.huge
local burstCenter = Vector2.zero

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Start leaning the camera toward a boomerang. Replaces any earlier follow.
function CatchFX.follow(getPosition: () -> Vector3?, isReturning: () -> boolean)
	follow = { GetPosition = getPosition, IsReturning = isReturning, Start = os.clock(), ReturnStart = nil }
end

-- Camera shake of `magnitude` studs, fading out over `duration` seconds.
function CatchFX.shake(magnitude: number, duration: number)
	kickStart = os.clock()
	kickMagnitude = magnitude
	kickDuration = math.max(duration, 1e-3)
end

function CatchFX.catch(worldPosition: Vector3)
	local now = os.clock()
	CatchFX.shake(Config.Feel.CameraKickMagnitude, Config.Feel.CameraKickDuration)
	burstStart = now
	local camera = Workspace.CurrentCamera
	if camera then
		local p = camera:WorldToViewportPoint(worldPosition)
		burstCenter = Vector2.new(p.X, p.Y)
	end
	flash.BackgroundTransparency = Config.Feel.FlashStartTransparency
end

local function followWeight(now: number): (number, Vector3?)
	local f = follow
	if not f then
		return 0, nil
	end
	local feel = Config.Feel
	local pos = f.GetPosition()
	if not pos then
		follow = nil
		return 0, nil
	end
	if not f.ReturnStart and f.IsReturning() then
		f.ReturnStart = now
	end
	local w = smooth((now - f.Start) / feel.CameraFollowInSeconds)
	if f.ReturnStart then
		local k = (now - f.ReturnStart) / feel.CameraFollowOutSeconds
		if k >= 1 then
			follow = nil
			return 0, nil
		end
		w *= 1 - smooth(k)
	end
	return w * feel.CameraFollowWeight, pos
end

local function restoreCamera()
	local camera = Workspace.CurrentCamera
	if baseCFrame and camera then
		camera.CFrame = baseCFrame
	end
	baseCFrame = nil
end

local function applyCamera()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local feel = Config.Feel
	local now = os.clock()
	local base = camera.CFrame
	local result = base
	local changed = false

	local w, pos = followWeight(now)
	if pos and w > 0 then
		local toTarget = pos - base.Position
		local distance = toTarget.Magnitude
		if distance > 1e-3 then
			local ahead = base.Position + base.LookVector * distance
			local eye = base.Position + toTarget.Unit * feel.CameraFollowPush * w
			result = CFrame.lookAt(eye, ahead:Lerp(pos, w))
			changed = true
		end
	end

	local kt = (now - kickStart) / kickDuration
	if kt < 1 then
		local m = kickMagnitude * (1 - kt)
		result += result.RightVector * ((math.random() * 2 - 1) * m) + result.UpVector * ((math.random() * 2 - 1) * m)
		changed = true
	end

	if changed then
		baseCFrame = base
		camera.CFrame = result
	end
end

local function buildGui()
	local feel = Config.Feel
	gui = Instance.new("ScreenGui")
	gui.Name = "CatchFX"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10

	flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = feel.FlashColor
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = gui

	for i = 1, feel.SpeedLineCount do
		local frame = Instance.new("Frame")
		frame.Name = "SpeedLine"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = feel.SpeedLineColor
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.Parent = gui
		-- Even spread with a little jitter so the burst doesn't look mechanical.
		local angle = (i + math.random() * 0.6 - 0.3) / feel.SpeedLineCount * 2 * math.pi
		lines[i] = { Frame = frame, Angle = angle }
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function updateGui()
	local feel = Config.Feel
	local now = os.clock()
	local ft = (now - burstStart) / feel.FlashSeconds
	flash.BackgroundTransparency = if ft < 1
		then feel.FlashStartTransparency + (1 - feel.FlashStartTransparency) * ft
		else 1

	local st = (now - burstStart) / feel.SpeedLineSeconds
	local active = st < 1
	local camera = Workspace.CurrentCamera
	local short = if camera then math.min(camera.ViewportSize.X, camera.ViewportSize.Y) else 600
	local ease = 1 - (1 - st) ^ 2
	local radius = short * (feel.SpeedLineStartRadius + (feel.SpeedLineEndRadius - feel.SpeedLineStartRadius) * ease)
	local length = short * feel.SpeedLineLength * (1 - st * 0.5)
	for _, line in lines do
		local frame = line.Frame
		frame.Visible = active
		if active then
			local dir = Vector2.new(math.cos(line.Angle), math.sin(line.Angle))
			local c = burstCenter + dir * (radius + length / 2)
			frame.Position = UDim2.fromOffset(c.X, c.Y)
			frame.Size = UDim2.fromOffset(length, feel.SpeedLineThickness * (1 - st * 0.6))
			frame.Rotation = math.deg(line.Angle)
			frame.BackgroundTransparency = st
		end
	end
end

function CatchFX.start()
	buildGui()
	RunService:BindToRenderStep("CatchFXRestore", Enum.RenderPriority.Camera.Value - 1, restoreCamera)
	RunService:BindToRenderStep("CatchFXApply", Enum.RenderPriority.Camera.Value + 1, function()
		applyCamera()
		updateGui()
	end)
end

return CatchFX
