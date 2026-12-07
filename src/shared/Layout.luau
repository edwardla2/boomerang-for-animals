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

-- Lane-local Z of the farthest point a throw may target right now.
function Layout.maxAimDistance(): number
	return Layout.zoneEnd(Config.World.ActiveZoneCount)
end

-- Where the boomerang leaves from and returns to.
function Layout.launchPoint(plotIndex: number): Vector3
	return Layout.plotOrigin(plotIndex) + Vector3.new(0, Config.Throw.LaunchHeight, 0)
end

-- Clamp a world-space aim point into plot `plotIndex`'s lane at flight height.
-- Callers must reject non-finite input first.
function Layout.clampAim(plotIndex: number, aimWorld: Vector3): Vector3
	local origin = Layout.plotOrigin(plotIndex)
	local half = Config.World.LaneWidth / 2 - Config.Throw.AimEdgeMargin
	local localX = math.clamp(aimWorld.X - origin.X, -half, half)
	local localZ = math.clamp(aimWorld.Z - origin.Z, Config.Throw.MinAimDistance, Layout.maxAimDistance())
	return Vector3.new(origin.X + localX, origin.Y + Config.Throw.LaunchHeight, origin.Z + localZ)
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
