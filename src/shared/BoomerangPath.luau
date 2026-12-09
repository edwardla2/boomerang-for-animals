--!strict
-- Deterministic boomerang flight. Out along a sideways half-ellipse to the
-- target (or the catch point), optional freeze-frame, then back along the
-- opposite side, so the whole flight draws a loop.
-- The server uses outboundPointAt() for hit tests; clients render positionAt().

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

type Flight = Types.Flight
type FlightPhase = Types.FlightPhase

local BoomerangPath = {}

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
end

local function curveWidth(distance: number): number
	local t = Config.Throw
	return math.clamp(distance * t.CurveWidthRatio, t.CurveWidthMin, t.CurveWidthMax)
end

-- Half-ellipse from `from` to `to`, bulging `width` studs to the right of travel
-- (right of the thrower on the way out, so the return bulges the other way).
local function arc(from: Vector3, to: Vector3, width: number, alpha: number): Vector3
	local half = (to - from) / 2
	local flat = Vector3.new(half.X, 0, half.Z)
	local side = if flat.Magnitude > 1e-3 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	local angle = math.pi * alpha
	local s = math.sin(angle)
	return (from + to) / 2 - half * math.cos(angle) + side * (width * s) + Vector3.yAxis * (Config.Throw.ArcHeight * s)
end

local function easeOut(x: number): number
	return 1 - (1 - x) ^ Config.Throw.OutboundEasePower
end

local function easeInOut(x: number): number
	return x * x * (3 - 2 * x)
end

-- Seconds for one leg of `distance` studs.
function BoomerangPath.legTime(distance: number): number
	local t = Config.Throw
	local span = Config.Aim.MaxDistance - Config.Aim.MinDistance
	local k = if span > 0 then math.clamp((distance - Config.Aim.MinDistance) / span, 0, 1) else 1
	return t.OutboundTimeMin + (t.OutboundTimeMax - t.OutboundTimeMin) * k
end

-- A flight that reaches its target and comes back empty.
function BoomerangPath.new(origin: Vector3, target: Vector3, startTime: number): Flight
	local distance = flatDistance(origin, target)
	local outboundTime = BoomerangPath.legTime(distance)
	return {
		Origin = origin,
		Target = target,
		StartTime = startTime,
		OutboundTime = outboundTime,
		OutboundWidth = curveWidth(distance),
		Caught = false,
		TurnTime = outboundTime,
		TurnPoint = target,
		FreezeTime = 0,
		ReturnTime = outboundTime * Config.Throw.ReturnTimeMultiplier,
	}
end

-- Outbound position `elapsed` seconds after release (ignores any catch).
function BoomerangPath.outboundPointAt(flight: Flight, elapsed: number): Vector3
	local x = math.clamp(elapsed / flight.OutboundTime, 0, 1)
	return arc(flight.Origin, flight.Target, flight.OutboundWidth, easeOut(x))
end

-- Outbound position at path fraction `alpha` (0 = launch, 1 = target), ignoring
-- timing. Used for the dotted aim preview.
function BoomerangPath.outboundPointAtAlpha(flight: Flight, alpha: number): Vector3
	return arc(flight.Origin, flight.Target, flight.OutboundWidth, math.clamp(alpha, 0, 1))
end

-- Same flight, but it grabs something `catchElapsed` seconds after release.
function BoomerangPath.withCatch(flight: Flight, catchElapsed: number): Flight
	local turnTime = math.clamp(catchElapsed, 0, flight.OutboundTime)
	local turnPoint = BoomerangPath.outboundPointAt(flight, turnTime)
	local returnDistance = flatDistance(turnPoint, flight.Origin)
	return {
		Origin = flight.Origin,
		Target = flight.Target,
		StartTime = flight.StartTime,
		OutboundTime = flight.OutboundTime,
		OutboundWidth = flight.OutboundWidth,
		Caught = true,
		TurnTime = turnTime,
		TurnPoint = turnPoint,
		FreezeTime = Config.Feel.FreezeFrameSeconds,
		ReturnTime = math.max(
			BoomerangPath.legTime(returnDistance) * Config.Throw.CarryReturnTimeMultiplier,
			Config.Throw.CarryReturnMinSeconds
		),
	}
end

-- Server time the boomerang is back at the origin.
function BoomerangPath.endTime(flight: Flight): number
	return flight.StartTime + flight.TurnTime + flight.FreezeTime + flight.ReturnTime
end

-- Position and phase at server time `time`. `returnTo` lets clients bring the
-- boomerang back to the thrower's live hand position instead of the origin.
function BoomerangPath.positionAt(flight: Flight, time: number, returnTo: Vector3?): (Vector3, FlightPhase)
	local e = time - flight.StartTime
	if e < flight.TurnTime then
		return BoomerangPath.outboundPointAt(flight, e), "Outbound"
	end
	e -= flight.TurnTime
	if e < flight.FreezeTime then
		return flight.TurnPoint, "Freeze"
	end
	e -= flight.FreezeTime
	local home = returnTo or flight.Origin
	if e < flight.ReturnTime then
		local width = curveWidth(flatDistance(flight.TurnPoint, home))
		return arc(flight.TurnPoint, home, width, easeInOut(e / flight.ReturnTime)), "Return"
	end
	return home, "Done"
end

return BoomerangPath
