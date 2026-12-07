--!strict
-- Pure geometry helpers derived from Config.World. Shared so server and
-- clients agree on where every plot, zone and aim limit is.

local Config = require(script.Parent.Config)

local Layout = {}

-- Front edge of plot `plotIndex`'s throwing platform at ground level.
function Layout.plotOrigin(plotIndex: number): Vector3
	local w = Config.World
	local x = (plotIndex - (w.PlotCount + 1) / 2) * w.PlotSpacing
	return Vector3.new(x, w.GroundY, w.OriginZ)
end

-- Lane-local Z where a zone begins.
function Layout.zoneStart(zoneIndex: number): number
	return Config.World.LaneStartGap + (zoneIndex - 1) * Config.World.ZoneLength
end

-- Lane-local Z where a zone ends.
function Layout.zoneEnd(zoneIndex: number): number
	return Layout.zoneStart(zoneIndex) + Config.World.ZoneLength
end

-- Where the boomerang leaves from and returns to.
function Layout.launchPoint(plotIndex: number): Vector3
	return Layout.plotOrigin(plotIndex) + Vector3.new(0, Config.Throw.LaunchHeight, 0)
end

-- Throw target for an aim: direction from the launch point toward
-- `pointerGround` (limited to Aim.MaxAngleDegrees either side of the lane),
-- `distance` studs out, then kept inside the lane edges. At flight height.
function Layout.aimTarget(plotIndex: number, pointerGround: Vector3, distance: number): Vector3
	local aim = Config.Aim
	local launch = Layout.launchPoint(plotIndex)
	local dx, dz = pointerGround.X - launch.X, pointerGround.Z - launch.Z
	local maxAngle = math.rad(aim.MaxAngleDegrees)
	local angle = if dx == 0 and dz == 0 then 0 else math.clamp(math.atan2(dx, dz), -maxAngle, maxAngle)
	local d = math.clamp(distance, aim.MinDistance, aim.MaxDistance)
	local half = Config.World.LaneWidth / 2 - aim.EdgeMargin
	local x = math.clamp(math.sin(angle) * d, -half, half)
	local z = math.cos(angle) * d
	return Vector3.new(launch.X + x, launch.Y, launch.Z + z)
end

-- Server check for a client-chosen target (call with finite input only).
function Layout.isValidTarget(plotIndex: number, target: Vector3): boolean
	local aim = Config.Aim
	local tol = aim.ValidationTolerance
	local launch = Layout.launchPoint(plotIndex)
	local dx, dz = target.X - launch.X, target.Z - launch.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	return dz > 0
		and distance <= aim.MaxDistance + tol
		and distance >= aim.MinDistance - tol
		and math.abs(dx) <= Config.World.LaneWidth / 2 - aim.EdgeMargin + tol
end

-- Which plot's lane contains this world X, or nil.
function Layout.plotIndexAtX(x: number): number?
	local w = Config.World
	local i = math.round(x / w.PlotSpacing + (w.PlotCount + 1) / 2)
	if i < 1 or i > w.PlotCount then
		return nil
	end
	if math.abs(x - Layout.plotOrigin(i).X) > w.LaneWidth / 2 then
		return nil
	end
	return i
end

return Layout
