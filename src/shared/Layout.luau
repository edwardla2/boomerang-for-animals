--!strict
-- Pure geometry helpers derived from Config.World. Shared so server and
-- clients agree on where every plot, zone and aim limit is.

local Config = require(script.Parent.Config)

local Layout = {}

-- Front edge of plot `plotIndex`'s throwing platform at ground level, centred on its field.
function Layout.plotOrigin(plotIndex: number): Vector3
	local w = Config.World
	local x = (plotIndex - (w.PlotCount + 1) / 2) * w.PlotSpacing
	return Vector3.new(x, w.GroundY, w.OriginZ)
end

-- Plot-local Z where a zone band begins (near edge).
function Layout.zoneStart(zoneIndex: number): number
	return Config.World.FieldStartGap + (zoneIndex - 1) * Config.World.ZoneDepth
end

-- Plot-local Z where a zone band ends (far edge).
function Layout.zoneEnd(zoneIndex: number): number
	return Layout.zoneStart(zoneIndex) + Config.World.ZoneDepth
end

-- Half-width of the area a target may sit in (inside the field walls).
local function targetHalfWidth(): number
	return Config.World.FieldWidth / 2 - Config.Aim.EdgeMargin
end

-- Where the boomerang leaves from and returns to.
function Layout.launchPoint(plotIndex: number): Vector3
	return Layout.plotOrigin(plotIndex) + Vector3.new(0, Config.Throw.LaunchHeight, 0)
end

-- Throwing spot: centre of the pad on top of the platform, facing the field (+Z).
function Layout.throwSpot(plotIndex: number): CFrame
	local w = Config.World
	local pos = Layout.plotOrigin(plotIndex) + Vector3.new(0, w.PlatformSize.Y, -Config.ThrowMode.SpotInset)
	return CFrame.lookAt(pos, pos + Vector3.zAxis)
end

-- Is `position` (a character root) standing on this plot's spot? `slack` widens it.
function Layout.isOnThrowSpot(plotIndex: number, position: Vector3, slack: number): boolean
	local tm = Config.ThrowMode
	local spot = Layout.throwSpot(plotIndex).Position
	local flat = Vector2.new(position.X - spot.X, position.Z - spot.Z).Magnitude
	local dy = position.Y - spot.Y
	return flat <= tm.SpotRadius + slack and dy >= -1 and dy <= tm.SpotMaxHeight
end

-- Throw target for an aim: direction from the launch point toward
-- `pointerGround` (limited to Aim.MaxAngleDegrees either side of straight out),
-- `distance` studs out, then kept inside the field walls. At flight height.
function Layout.aimTarget(plotIndex: number, pointerGround: Vector3, distance: number): Vector3
	local aim = Config.Aim
	local launch = Layout.launchPoint(plotIndex)
	local dx, dz = pointerGround.X - launch.X, pointerGround.Z - launch.Z
	local maxAngle = math.rad(aim.MaxAngleDegrees)
	local angle = if dx == 0 and dz == 0 then 0 else math.clamp(math.atan2(dx, dz), -maxAngle, maxAngle)
	local d = math.clamp(distance, aim.MinDistance, aim.MaxDistance)
	local half = targetHalfWidth()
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
		and math.abs(dx) <= targetHalfWidth() + tol
end

return Layout
