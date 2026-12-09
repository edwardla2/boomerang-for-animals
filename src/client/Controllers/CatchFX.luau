--!strict
-- Local-only anime juice for your own throws (GDD §1b):
--   release(): quick camera push-in, a flash and radial speed lines from the
--              screen centre.
--   follow():  the camera glides out after the boomerang, then eases back once
--              it turns around.
--   catch():   impact frame: a stark black-and-white frame during the
--              freeze, a white flash, dark ink lines bursting from the catch,
--              a lunge toward it and a heavy screen shake.
--   shake():   generic camera shake (also used by the throw-mode banner).
-- The freeze itself is part of the shared flight timeline (BoomerangPath).
-- Camera offsets are applied after the camera updates (default camera or
-- ThrowModeController) and removed before the next update, so neither ever
-- sees them.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

type Follow = {
	GetPosition: () -> Vector3?, -- nil = boomerang gone
	IsReturning: () -> boolean,
	Start: number,
	ReturnStart: number?,
	MaxDistance: number, -- farthest the boomerang has been from the camera (for push scaling)
}

type Line = {
	Frame: Frame,
	Angle: number,
}

-- One pool of screen-space lines bursting outward from a point.
type Burst = {
	Lines: { Line },
	Start: number,
	Center: Vector2,
	Seconds: number,
	Thickness: number,
	Length: number,
	StartRadius: number,
	EndRadius: number,
}

local CatchFX = {}

local follow: Follow? = nil
local shakeStart = -math.huge
local shakeMagnitude = 0
local shakeDuration = 1
local pushStart = -math.huge
local punchStart = -math.huge
local punchTarget: Vector3? = nil
local impactStart = -math.huge
local baseCFrame: CFrame? = nil -- camera before our offset, restored next frame

local gui: ScreenGui
local flash: Frame
local flashStart = -math.huge
local flashFrom = 1
local flashSeconds = 1
local releaseBurst: Burst
local impactBurst: Burst
local impactColor: ColorCorrectionEffect

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function easeOut(k: number): number
	k = math.clamp(k, 0, 1)
	return 1 - (1 - k) ^ 3
end

local function shortSide(): number
	local camera = Workspace.CurrentCamera
	return if camera then math.min(camera.ViewportSize.X, camera.ViewportSize.Y) else 600
end

local function startFlash(color: Color3, fromTransparency: number, seconds: number)
	flash.BackgroundColor3 = color
	flashStart = os.clock()
	flashFrom = fromTransparency
	flashSeconds = math.max(seconds, 1e-3)
	flash.BackgroundTransparency = fromTransparency
end

-- Camera shake of `magnitude` studs, fading out over `duration` seconds.
function CatchFX.shake(magnitude: number, duration: number)
	shakeStart = os.clock()
	shakeMagnitude = magnitude
	shakeDuration = math.max(duration, 1e-3)
end

-- Start following a boomerang. Replaces any earlier follow.
function CatchFX.follow(getPosition: () -> Vector3?, isReturning: () -> boolean)
	follow = {
		GetPosition = getPosition,
		IsReturning = isReturning,
		Start = os.clock(),
		ReturnStart = nil,
		MaxDistance = 0,
	}
end

function CatchFX.stopFollow()
	follow = nil
end

-- The local player let go of a throw.
function CatchFX.release()
	local feel = Config.Feel
	pushStart = os.clock()
	startFlash(feel.ReleaseFlashColor, feel.ReleaseFlashStartTransparency, feel.ReleaseFlashSeconds)
	local camera = Workspace.CurrentCamera
	releaseBurst.Center = if camera then camera.ViewportSize / 2 else Vector2.zero
	releaseBurst.Start = os.clock()
end

-- The local player's boomerang landed back in the hand carrying an animal:
-- a small glowing flash ball and light at `worldPosition`, and a tiny shake.
function CatchFX.land(worldPosition: Vector3)
	local ret = Config.Return
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = ret.LandFlashColor
	ball.Size = Vector3.one * 0.4
	ball.CFrame = CFrame.new(worldPosition)
	ball.Transparency = 0.1
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = ret.LandFlashColor
	light.Brightness = ret.LandLightBrightness
	light.Range = ret.LandFlashSize * 3
	light.Parent = ball
	ball.Parent = Workspace
	local info = TweenInfo.new(ret.LandFlashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ball, info, { Size = Vector3.one * ret.LandFlashSize, Transparency = 1 }):Play()
	TweenService:Create(light, info, { Brightness = 0 }):Play()
	task.delay(ret.LandFlashSeconds + 0.05, function()
		ball:Destroy()
	end)
	CatchFX.shake(ret.LandShakeMagnitude, ret.LandShakeSeconds)
end

-- The local player's boomerang grabbed an animal at `worldPosition`.
function CatchFX.catch(worldPosition: Vector3)
	local feel = Config.Feel
	local now = os.clock()
	impactStart = now
	punchStart = now
	punchTarget = worldPosition
	CatchFX.shake(feel.ImpactShakeMagnitude, feel.ImpactShakeSeconds)
	startFlash(feel.FlashColor, feel.FlashStartTransparency, feel.FlashSeconds)
	local camera = Workspace.CurrentCamera
	if camera then
		local p = camera:WorldToViewportPoint(worldPosition)
		impactBurst.Center = Vector2.new(p.X, p.Y)
	end
	impactBurst.Start = now
end

---------------------------------------------------------------------------
-- Camera
---------------------------------------------------------------------------
local function followOffset(base: CFrame, now: number): CFrame?
	local f = follow
	if not f then
		return nil
	end
	local feel = Config.Feel
	local pos = f.GetPosition()
	if not pos then
		follow = nil
		return nil
	end
	if not f.ReturnStart and f.IsReturning() then
		f.ReturnStart = now
	end
	local w = smooth((now - f.Start) / feel.CameraFollowInSeconds)
	if f.ReturnStart then
		local k = (now - f.ReturnStart) / feel.CameraFollowOutSeconds
		if k >= 1 then
			follow = nil
			return nil
		end
		w *= 1 - smooth(k)
	end
	w *= feel.CameraFollowWeight
	local toTarget = pos - base.Position
	local distance = toTarget.Magnitude
	if distance < 1e-3 or w <= 0 then
		return nil
	end
	f.MaxDistance = math.max(f.MaxDistance, distance)
	-- Glide forward (flat, along the view) more the farther out it is, and turn toward it.
	local flatLook = Vector3.new(base.LookVector.X, 0, base.LookVector.Z)
	local forward = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.zero
	local reach = math.clamp(distance / math.max(f.MaxDistance, 1), 0, 1)
	local eye = base.Position + forward * (feel.CameraFollowPush * w * reach)
	local ahead = base.Position + base.LookVector * distance
	return CFrame.lookAt(eye, ahead:Lerp(pos, w))
end

local function pushWeight(now: number): number
	local feel = Config.Feel
	local t = now - pushStart
	if t < 0 then
		return 0
	end
	if t < feel.PushInSeconds then
		return easeOut(t / feel.PushInSeconds)
	end
	t -= feel.PushInSeconds + feel.PushHoldSeconds
	if t < 0 then
		return 1
	end
	return 1 - smooth(t / feel.PushOutSeconds)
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

	local followed = followOffset(base, now)
	if followed then
		result = followed
		changed = true
	end

	local push = pushWeight(now)
	if push > 0 then
		result += base.LookVector * (feel.PushInDistance * push)
		changed = true
	end

	local pt = (now - punchStart) / feel.ImpactPunchSeconds
	local target = punchTarget
	if target and pt < 1 then
		local toward = target - result.Position
		if toward.Magnitude > 1e-3 then
			-- Lunge in fast, ease back out.
			local k = if pt < 0.25 then easeOut(pt / 0.25) else 1 - smooth((pt - 0.25) / 0.75)
			result += toward.Unit * (feel.ImpactPunchDistance * k)
			changed = true
		end
	end

	local st = (now - shakeStart) / shakeDuration
	if st < 1 then
		local m = shakeMagnitude * (1 - st) ^ 2
		result += result.RightVector * ((math.random() * 2 - 1) * m) + result.UpVector * ((math.random() * 2 - 1) * m)
		changed = true
	end

	if changed then
		baseCFrame = base
		camera.CFrame = result
	end
end

---------------------------------------------------------------------------
-- Screen effects
---------------------------------------------------------------------------
local function newBurst(
	count: number,
	color: Color3,
	seconds: number,
	thickness: number,
	length: number,
	startRadius: number,
	endRadius: number
): Burst
	local lines = {}
	for i = 1, count do
		local frame = Instance.new("Frame")
		frame.Name = "SpeedLine"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.ZIndex = 2
		frame.Parent = gui
		-- Even spread with a little jitter so the burst doesn't look mechanical.
		local angle = (i + math.random() * 0.6 - 0.3) / count * 2 * math.pi
		lines[i] = { Frame = frame, Angle = angle }
	end
	return {
		Lines = lines,
		Start = -math.huge,
		Center = Vector2.zero,
		Seconds = seconds,
		Thickness = thickness,
		Length = length,
		StartRadius = startRadius,
		EndRadius = endRadius,
	}
end

local function updateBurst(burst: Burst, now: number)
	local st = (now - burst.Start) / burst.Seconds
	local active = st >= 0 and st < 1
	local short = shortSide()
	local ease = easeOut(st)
	local radius = short * (burst.StartRadius + (burst.EndRadius - burst.StartRadius) * ease)
	local length = short * burst.Length * (1 - st * 0.5)
	for _, line in burst.Lines do
		local frame = line.Frame
		frame.Visible = active
		if active then
			local dir = Vector2.new(math.cos(line.Angle), math.sin(line.Angle))
			local c = burst.Center + dir * (radius + length / 2)
			frame.Position = UDim2.fromOffset(c.X, c.Y)
			frame.Size = UDim2.fromOffset(length, burst.Thickness * (1 - st * 0.6))
			frame.Rotation = math.deg(line.Angle)
			frame.BackgroundTransparency = st
		end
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

	releaseBurst = newBurst(
		feel.ReleaseLineCount,
		feel.ReleaseLineColor,
		feel.ReleaseLineSeconds,
		feel.ReleaseLineThickness,
		feel.ReleaseLineLength,
		feel.ReleaseLineStartRadius,
		feel.ReleaseLineEndRadius
	)
	impactBurst = newBurst(
		feel.SpeedLineCount,
		feel.SpeedLineColor,
		feel.SpeedLineSeconds,
		feel.SpeedLineThickness,
		feel.SpeedLineLength,
		feel.SpeedLineStartRadius,
		feel.SpeedLineEndRadius
	)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Impact frame colour grade (local; Lighting effects made on the client stay local).
	impactColor = Instance.new("ColorCorrectionEffect")
	impactColor.Name = "ImpactFrame"
	impactColor.Enabled = false
	impactColor.Parent = Lighting
end

local function updateGui()
	local feel = Config.Feel
	local now = os.clock()
	local ft = (now - flashStart) / flashSeconds
	flash.BackgroundTransparency = if ft < 1 then flashFrom + (1 - flashFrom) * easeOut(ft) else 1

	local impact = now - impactStart < feel.ImpactFrameSeconds
	impactColor.Enabled = impact
	if impact then
		impactColor.Saturation = feel.ImpactSaturation
		impactColor.Contrast = feel.ImpactContrast
		impactColor.Brightness = feel.ImpactBrightness
	end

	updateBurst(releaseBurst, now)
	updateBurst(impactBurst, now)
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
