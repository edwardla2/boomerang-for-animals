--!strict
-- Code-driven throw animation (no animation asset): a one-shot overhand swing
-- of the right arm on release. play(character) runs on every client for every
-- thrower, because Motor6D.Transform writes are local and don't replicate.
-- The write happens in PreSimulation, after the Animator has posed the rig.
-- Joints may be Motor6Ds or AnimationConstraints (newer avatar rigs); both
-- expose Transform.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

type Joint = Motor6D | AnimationConstraint

type Swing = {
	Motor: Joint,
	Axis: Vector3, -- joint-space axis; negative angle = arm back
	Start: number, -- os.clock() of release
}

local ThrowSwing = {}

local swings: { [Model]: Swing } = {}

local function asJoint(instance: Instance?): Joint?
	if instance and (instance:IsA("Motor6D") or instance:IsA("AnimationConstraint")) then
		return instance :: any
	end
	return nil
end

local function shoulderFor(character: Model): (Joint?, Vector3)
	local upperArm = character:FindFirstChild("RightUpperArm")
	local r15 = asJoint(upperArm and upperArm:FindFirstChild("RightShoulder"))
	if r15 then
		return r15, Vector3.xAxis
	end
	local torso = character:FindFirstChild("Torso")
	local r6 = torso and torso:FindFirstChild("Right Shoulder")
	if r6 and r6:IsA("Motor6D") then
		return r6, Vector3.zAxis
	end
	return nil, Vector3.xAxis
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- Shoulder angle in degrees `t` seconds after release, or nil when finished.
local function angleAt(t: number): number?
	local f = Config.Feel
	local back, fwd = -f.SwingBackDegrees, f.SwingForwardDegrees
	if t < f.SwingBackSeconds then
		return back * smooth(t / f.SwingBackSeconds)
	end
	t -= f.SwingBackSeconds
	if t < f.SwingForwardSeconds then
		local k = t / f.SwingForwardSeconds
		return back + (fwd - back) * (1 - (1 - k) ^ 3)
	end
	t -= f.SwingForwardSeconds
	if t < f.SwingRecoverSeconds then
		return fwd * (1 - smooth(t / f.SwingRecoverSeconds))
	end
	return nil
end

function ThrowSwing.play(character: Model?)
	if not character then
		return
	end
	local motor, axis = shoulderFor(character)
	if motor then
		swings[character] = { Motor = motor, Axis = axis, Start = os.clock() }
	end
end

function ThrowSwing.start()
	RunService.PreSimulation:Connect(function()
		local now = os.clock()
		for character, swing in swings do
			local degrees = if swing.Motor.Parent then angleAt(now - swing.Start) else nil
			if degrees then
				swing.Motor.Transform = CFrame.fromAxisAngle(swing.Axis, math.rad(degrees))
			else
				swings[character] = nil
			end
		end
	end)
end

return ThrowSwing
