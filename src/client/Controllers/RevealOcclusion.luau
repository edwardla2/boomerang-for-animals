--!strict
-- Keeps the catch reveal's view clear: anything between the camera and the
-- subject (boomerang, egg, hatched animal), or wrapped around the camera
-- itself, fades out on this client only (LocalTransparencyModifier), and
-- comes back when it's out of the way or the reveal ends.
-- Most world parts have CanQuery off, so this does its own segment-vs-box
-- test against parts collected near the throw path at the start.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local RevealOcclusion = {}

local O = Config.Reveal.Occlusion

local candidates: { BasePart } = {}
local current: { [BasePart]: number } = {} -- part -> applied modifier
local wanted: { [BasePart]: boolean } = {}

-- Slab test on one axis: narrows [tMin, tMax]; nil = no overlap.
local function slab(o: number, v: number, h: number, tMin: number, tMax: number): (number?, number)
	if math.abs(v) < 1e-6 then
		if o < -h or o > h then
			return nil, tMax
		end
		return tMin, tMax
	end
	local t1, t2 = (-h - o) / v, (h - o) / v
	if t1 > t2 then
		t1, t2 = t2, t1
	end
	tMin, tMax = math.max(tMin, t1), math.min(tMax, t2)
	if tMin > tMax then
		return nil, tMax
	end
	return tMin, tMax
end

-- Does the segment a -> b (expanded by `radius`) touch the part's box?
local function segmentHitsBox(part: BasePart, a: Vector3, b: Vector3, radius: number): boolean
	local cf = part.CFrame
	local h = part.Size / 2 + Vector3.one * radius
	local o = cf:PointToObjectSpace(a)
	local d = cf:VectorToObjectSpace(b - a)
	local tMin: number?, tMax = 0, 1
	tMin, tMax = slab(o.X, d.X, h.X, tMin :: number, tMax)
	if not tMin then
		return false
	end
	tMin, tMax = slab(o.Y, d.Y, h.Y, tMin, tMax)
	if not tMin then
		return false
	end
	tMin = slab(o.Z, d.Z, h.Z, tMin, tMax)
	return tMin ~= nil
end

local function restore(part: BasePart)
	if part.Parent then
		part.LocalTransparencyModifier = 0
	end
	current[part] = nil
end

-- Collect world parts near the throw path (from `from` to `to`). `ignore`
-- holds the reveal's own models, the local character, etc.
function RevealOcclusion.begin(from: Vector3, to: Vector3, ignore: { Instance })
	RevealOcclusion.clear()
	local flat = Vector3.new(1, 0, 1)
	local a, b = from * flat, to * flat
	local ab = b - a
	local len2 = math.max(ab:Dot(ab), 1e-6)
	local groundTop = Config.World.GroundY + O.FloorClearance
	local function ignored(inst: Instance): boolean
		for _, root in ignore do
			if inst == root or inst:IsDescendantOf(root) then
				return true
			end
		end
		return false
	end
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and not d:IsA("Terrain") then
			local p = d.Position
			-- Skip floors: anything whose top is at ground level.
			if p.Y + d.Size.Y / 2 > groundTop and not ignored(d) then
				local q = p * flat
				local t = math.clamp((q - a):Dot(ab) / len2, 0, 1)
				local dist = (q - (a + ab * t)).Magnitude - d.Size.Magnitude / 2
				if dist <= O.PathMargin then
					table.insert(candidates, d)
				end
			end
		end
	end
end

-- Per frame: fade what blocks the view from `eye` to each subject point.
function RevealOcclusion.update(eye: Vector3, subjects: { Vector3 }, dt: number)
	table.clear(wanted)
	for _, part in candidates do
		if part.Parent then
			local block = (part.CFrame:PointToObjectSpace(eye)):Abs()
			local half = part.Size / 2 + Vector3.one * O.NearRadius
			local inside = block.X <= half.X and block.Y <= half.Y and block.Z <= half.Z
			if inside then
				wanted[part] = true
			else
				for _, s in subjects do
					if segmentHitsBox(part, eye, s, O.Radius) then
						wanted[part] = true
						break
					end
				end
			end
		end
	end
	local step = math.clamp(dt * O.FadeSpeed, 0, 1)
	for part in wanted do
		local m = current[part] or 0
		m += (O.FadeTo - m) * step
		current[part] = m
		part.LocalTransparencyModifier = m
	end
	for part, m in current do
		if not wanted[part] then
			m -= m * step
			if m < 0.02 or not part.Parent then
				restore(part)
			else
				current[part] = m
				part.LocalTransparencyModifier = m
			end
		end
	end
end

function RevealOcclusion.clear()
	for part in current do
		restore(part)
	end
	table.clear(current)
	table.clear(candidates)
end

return RevealOcclusion
