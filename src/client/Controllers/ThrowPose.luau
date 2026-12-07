--!strict
-- Code-driven throw poses (no animation assets), written to R15 joint
-- Transforms in PreSimulation, after the Animator has posed the rig.
--   Stance:  every player in throw mode ("InThrowMode") takes a throwing
--            stance, on every client.
--   Wind-up: the local player pulls into an exaggerated wind-up while holding
--            to aim (local only: other players see stance -> release).
--   Release: a fast whip into the release pose, a held follow-through, then
--            back to the stance. Played on every client for every thrower.
-- Angles live in Config.Pose, timings in Config.Feel. Joints may be Motor6Ds
-- or AnimationConstraints; both expose Transform.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

type Joint = Motor6D | AnimationConstraint
type Pose = { [string]: Vector3 }

type State = {
	Joints: { [string]: Joint },
	Stance: number, -- 0..1 blend
	WindUp: number, -- 0..1 blend
	Holding: boolean,
	ReleaseStart: number?,
	ReleaseFrom: Pose, -- pose at the moment of release
	Current: Pose,
}

local ThrowPose = {}

-- R15 joint name -> the part that holds it.
local JOINT_PARTS = {
	Waist = "UpperTorso",
	RightShoulder = "RightUpperArm",
	LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm",
	RightHip = "RightUpperLeg",
	LeftHip = "LeftUpperLeg",
	RightKnee = "RightLowerLeg",
	LeftKnee = "LeftLowerLeg",
}

local states: { [Model]: State } = {}
local localHolding = false

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function easeOutCubic(k: number): number
	k = math.clamp(k, 0, 1)
	return 1 - (1 - k) ^ 3
end

local function asJoint(instance: Instance?): Joint?
	if instance and (instance:IsA("Motor6D") or instance:IsA("AnimationConstraint")) then
		return instance :: any
	end
	return nil
end

local function findJoints(character: Model): { [string]: Joint }
	local joints = {}
	for name, partName in JOINT_PARTS do
		local part = character:FindFirstChild(partName)
		local joint = asJoint(part and part:FindFirstChild(name))
		if joint then
			joints[name] = joint
		end
	end
	return joints
end

local function lerpPose(a: Pose, b: Pose, k: number): Pose
	local out: Pose = {}
	for name in JOINT_PARTS do
		local va = a[name] or Vector3.zero
		local vb = b[name] or Vector3.zero
		out[name] = va:Lerp(vb, k)
	end
	return out
end

local EMPTY: Pose = {}

local function stateFor(character: Model): State
	local s = states[character]
	if not s then
		s = {
			Joints = findJoints(character),
			Stance = 0,
			WindUp = 0,
			Holding = false,
			ReleaseStart = nil,
			ReleaseFrom = EMPTY,
			Current = EMPTY,
		}
		states[character] = s
	end
	return s
end

-- Local player started / stopped holding to aim.
function ThrowPose.setWindUp(holding: boolean)
	localHolding = holding
end

-- A thrower let go: whip into the release pose.
function ThrowPose.release(character: Model?)
	if not character then
		return
	end
	local s = stateFor(character)
	s.ReleaseFrom = s.Current
	s.ReleaseStart = os.clock()
	s.WindUp = 0
	if Players:GetPlayerFromCharacter(character) == Players.LocalPlayer then
		localHolding = false
	end
end

local function approach(value: number, goal: number, seconds: number, dt: number): number
	if seconds <= 0 then
		return goal
	end
	local step = dt / seconds
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

local function step(dt: number)
	local feel = Config.Feel
	local poses = Config.Pose
	local now = os.clock()

	-- Everyone in throw mode gets a state (for the stance).
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and player:GetAttribute("InThrowMode") == true then
			stateFor(character)
		end
	end

	for character, s in states do
		if not character.Parent then
			states[character] = nil
			continue
		end
		local player = Players:GetPlayerFromCharacter(character)
		local inMode = player ~= nil and player:GetAttribute("InThrowMode") == true
		local isLocal = player == Players.LocalPlayer
		s.Stance = approach(s.Stance, if inMode then 1 else 0, feel.StanceBlendSeconds, dt)
		local holding = isLocal and localHolding and inMode and s.ReleaseStart == nil
		s.WindUp = approach(s.WindUp, if holding then 1 else 0, feel.WindUpSeconds, dt)

		local base = lerpPose(EMPTY, poses.Stance, smooth(s.Stance))
		local pose = lerpPose(base, poses.WindUp, easeOutCubic(s.WindUp))

		local start = s.ReleaseStart
		if start then
			local t = now - start
			local whip, hold, recover = feel.WhipSeconds, feel.FollowThroughHoldSeconds, feel.RecoverSeconds
			if t < whip then
				pose = lerpPose(s.ReleaseFrom, poses.Release, easeOutCubic(t / whip))
			elseif t < whip + hold then
				pose = lerpPose(EMPTY, poses.Release, 1)
			elseif t < whip + hold + recover then
				pose = lerpPose(poses.Release, base, smooth((t - whip - hold) / recover))
			else
				s.ReleaseStart = nil
			end
		end

		if s.Stance <= 0 and s.WindUp <= 0 and not s.ReleaseStart then
			states[character] = nil -- hand the joints back to the Animator
			continue
		end
		s.Current = pose
		for name, joint in s.Joints do
			local d = pose[name]
			if d and joint.Parent then
				joint.Transform = CFrame.Angles(math.rad(d.X), math.rad(d.Y), math.rad(d.Z))
			end
		end
	end
end

function ThrowPose.start()
	RunService.PreSimulation:Connect(step)
end

return ThrowPose
