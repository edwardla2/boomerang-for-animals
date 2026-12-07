--!strict
-- Procedural throwing arm on the right shoulder (no animation asset yet).
-- setWindup(character, 0..1) pulls the arm back while charging (local player);
-- play(character) swings it forward on release (any thrower, on every client).
-- Overrides the shoulder Motor6D.Transform in PreSimulation, which runs after
-- the Animator has written this frame's pose (C0 is read-only on characters).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

type State = {
	Motor: Motor6D,
	Axis: Vector3, -- rotation axis in joint space; positive angle = arm forward/up
	Windup: number, -- 0..1
	SwingStart: number?, -- os.clock() of release
}

local ArmSwing = {}

local states: { [Model]: State } = {}

local function shoulderFor(character: Model): (Motor6D?, Vector3)
	local upperArm = character:FindFirstChild("RightUpperArm")
	local r15 = upperArm and upperArm:FindFirstChild("RightShoulder")
	if r15 and r15:IsA("Motor6D") then
		return r15, Vector3.xAxis
	end
	local torso = character:FindFirstChild("Torso")
	local r6 = torso and torso:FindFirstChild("Right Shoulder")
	if r6 and r6:IsA("Motor6D") then
		return r6, Vector3.zAxis
	end
	return nil, Vector3.xAxis
end

local function stateFor(character: Model): State?
	local s = states[character]
	if s and s.Motor.Parent then
		return s
	end
	local motor, axis = shoulderFor(character)
	if not motor then
		return nil
	end
	local newState: State = { Motor = motor, Axis = axis, Windup = 0, SwingStart = nil }
	states[character] = newState
	character.Destroying:Once(function()
		states[character] = nil
	end)
	return newState
end

function ArmSwing.setWindup(character: Model?, fraction: number)
	local s = character and stateFor(character)
	if s then
		s.Windup = math.clamp(fraction, 0, 1)
	end
end

function ArmSwing.play(character: Model?)
	local s = character and stateFor(character)
	if s then
		s.SwingStart = os.clock()
	end
end

-- Degrees for the current state (negative = back, positive = forward).
local function angleFor(s: State, now: number): number?
	local feel = Config.Feel
	if s.SwingStart then
		local t = now - s.SwingStart
		local from = -feel.WindupDegrees * s.Windup
		if t < feel.SwingSeconds then
			local k = t / feel.SwingSeconds
			return from + (feel.SwingForwardDegrees - from) * (1 - (1 - k) ^ 3)
		end
		t -= feel.SwingSeconds
		if t < feel.SwingRecoverSeconds then
			local k = t / feel.SwingRecoverSeconds
			return feel.SwingForwardDegrees * (1 - k * k * (3 - 2 * k))
		end
		s.SwingStart = nil
		s.Windup = 0
		return nil
	end
	if s.Windup > 0 then
		return -feel.WindupDegrees * s.Windup
	end
	return nil
end

function ArmSwing.start()
	RunService.PreSimulation:Connect(function()
		local now = os.clock()
		for character, s in states do
			if not s.Motor.Parent then
				states[character] = nil
				continue
			end
			local degrees = angleFor(s, now)
			if degrees then
				s.Motor.Transform = CFrame.fromAxisAngle(s.Axis, math.rad(degrees))
			end
		end
	end)
end

return ArmSwing
