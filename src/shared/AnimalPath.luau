--!strict
-- Deterministic animal movement. An animal walks from the far end of its zone
-- toward the platform, weaving side to side, then despawns at the near end.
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

	local amp1 = rng:NextNumber(s.WanderAmplitudeMin, s.WanderAmplitudeMax)
	local amp2 = amp1 * s.WanderSecondaryRatio
	local freq1 = rng:NextNumber(s.WanderFrequencyMin, s.WanderFrequencyMax)
	local freq2 = freq1 * s.WanderSecondaryFrequencyScale
	local phase1 = rng:NextNumber(0, TAU)
	local phase2 = rng:NextNumber(0, TAU)

	local halfRoom = math.max(0, Config.World.LaneWidth / 2 - s.EdgeMargin - amp1 - amp2)
	local baseX = rng:NextNumber(-halfRoom, halfRoom)

	local startZ = Layout.zoneEnd(zoneIndex) - s.ZoneInset
	local endZ = Layout.zoneStart(zoneIndex) + s.ZoneInset

	return {
		Origin = Layout.plotOrigin(plotIndex),
		StartZ = startZ,
		EndZ = endZ,
		BaseX = baseX,
		Amp1 = amp1,
		Freq1 = freq1,
		Phase1 = phase1,
		Amp2 = amp2,
		Freq2 = freq2,
		Phase2 = phase2,
		Speed = speed,
		SpawnTime = spawnTime,
		Duration = (startZ - endZ) / speed,
	}
end

function AnimalPath.isActive(path: AnimalPath, time: number): boolean
	local elapsed = time - path.SpawnTime
	return elapsed >= 0 and elapsed <= path.Duration
end

function AnimalPath.positionAt(path: AnimalPath, time: number): Vector3
	local e = math.clamp(time - path.SpawnTime, 0, path.Duration)
	local x = path.BaseX
		+ path.Amp1 * math.sin(TAU * path.Freq1 * e + path.Phase1)
		+ path.Amp2 * math.sin(TAU * path.Freq2 * e + path.Phase2)
	local z = path.StartZ - path.Speed * e
	return path.Origin + Vector3.new(x, 0, z)
end

-- Ground-level CFrame facing the direction of travel.
function AnimalPath.cframeAt(path: AnimalPath, time: number): CFrame
	local e = math.clamp(time - path.SpawnTime, 0, path.Duration)
	local vx = path.Amp1 * TAU * path.Freq1 * math.cos(TAU * path.Freq1 * e + path.Phase1)
		+ path.Amp2 * TAU * path.Freq2 * math.cos(TAU * path.Freq2 * e + path.Phase2)
	local pos = AnimalPath.positionAt(path, time)
	return CFrame.lookAt(pos, pos + Vector3.new(vx, 0, -path.Speed))
end

return AnimalPath
