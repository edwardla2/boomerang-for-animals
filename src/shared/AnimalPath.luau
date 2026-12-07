--!strict
-- Deterministic animal movement. An animal appears at one side of its field
-- band and walks sideways along a row, turning round at the field edges, for a
-- few crossings, then despawns at an edge. It never walks toward the player.
-- Server (hit tests) and clients (rendering) evaluate the same function.

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.Layout)
local Types = require(script.Parent.Types)

type AnimalPath = Types.AnimalPath

local TAU = 2 * math.pi

local AnimalPath = {}

function AnimalPath.new(
	plotIndex: number,
	zoneIndex: number,
	speed: number,
	seed: number,
	spawnTime: number
): AnimalPath
	local s = Config.Spawning
	local rng = Random.new(seed)

	local wobbleAmp = rng:NextNumber(s.WobbleAmplitudeMin, s.WobbleAmplitudeMax)
	local wobbleFreq = rng:NextNumber(s.WobbleFrequencyMin, s.WobbleFrequencyMax)
	local wobblePhase = rng:NextNumber(0, TAU)
	local nearZ = Layout.zoneStart(zoneIndex) + s.RowInset + wobbleAmp
	local farZ = Layout.zoneEnd(zoneIndex) - s.RowInset - wobbleAmp
	local rowZ = rng:NextNumber(nearZ, math.max(nearZ, farZ))
	local dir = if rng:NextInteger(0, 1) == 0 then 1 else -1
	local crossings = rng:NextInteger(s.CrossingsMin, s.CrossingsMax)
	local halfWidth = math.max(1, Config.World.FieldWidth / 2 - s.EdgeMargin)

	return {
		Origin = Layout.plotOrigin(plotIndex),
		RowZ = rowZ,
		Dir = dir,
		HalfWidth = halfWidth,
		Crossings = crossings,
		WobbleAmp = wobbleAmp,
		WobbleFreq = wobbleFreq,
		WobblePhase = wobblePhase,
		Speed = speed,
		SpawnTime = spawnTime,
		Duration = crossings * 2 * halfWidth / speed,
	}
end

function AnimalPath.isActive(path: AnimalPath, time: number): boolean
	local elapsed = time - path.SpawnTime
	return elapsed >= 0 and elapsed <= path.Duration
end

-- Studs walked, clamped to the path.
local function walked(path: AnimalPath, time: number): (number, number)
	local e = math.clamp(time - path.SpawnTime, 0, path.Duration)
	return path.Speed * e, e
end

-- Plot-local X after walking `d` studs, and the current heading sign (+1 = +X).
local function sideways(path: AnimalPath, d: number): (number, number)
	local span = 2 * path.HalfWidth
	local p = d % (2 * span)
	local along = if p <= span then p else 2 * span - p
	local heading = if p < span then 1 else -1
	return path.Dir * (along - path.HalfWidth), path.Dir * heading
end

function AnimalPath.positionAt(path: AnimalPath, time: number): Vector3
	local d, e = walked(path, time)
	local x = sideways(path, d)
	local z = path.RowZ + path.WobbleAmp * math.sin(TAU * path.WobbleFreq * e + path.WobblePhase)
	return path.Origin + Vector3.new(x, 0, z)
end

-- Ground-level CFrame facing the direction of travel. Near each turn the
-- facing swings round through "toward the player" (-Z) so turns read clearly.
function AnimalPath.cframeAt(path: AnimalPath, time: number): CFrame
	local d = walked(path, time)
	local _, heading = sideways(path, d)
	local yaw = if heading > 0 then -math.pi / 2 else math.pi / 2 -- facing +X / -X (models face -Z)
	local span = 2 * path.HalfWidth
	local turnStuds = Config.Spawning.TurnStuds
	local turnIndex = math.floor(d / span + 0.5)
	local fromTurn = d - turnIndex * span
	if turnIndex > 0 and turnIndex < path.Crossings and math.abs(fromTurn) < turnStuds then
		local k = (fromTurn + turnStuds) / (2 * turnStuds)
		local smooth = k * k * (3 - 2 * k)
		-- Yaw before this turn (+-pi/2) swinging to its opposite, passing 0 (facing -Z).
		local before = if fromTurn >= 0 then -yaw else yaw
		yaw = before * (1 - 2 * smooth)
	end
	return CFrame.new(AnimalPath.positionAt(path, time)) * CFrame.Angles(0, yaw, 0)
end

return AnimalPath
