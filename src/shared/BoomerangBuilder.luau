--!strict
-- Builds a boomerang model from a tier's look (Config.Boomerangs[i].Look).
-- Every tier shares the sleek shape in Config.BoomerangShape: two tapered
-- blades meeting at an elbow hub, lying flat in the model's XZ plane and
-- spinning about Y. The look sets the body material/colour, the neon edges,
-- the glow and the trail colour; Effect adds an extra layer per element.
-- Pivot (PrimaryPart "Hub") is the shape's centroid, so spinning stays balanced.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

type BoomerangLook = Types.BoomerangLook

local BoomerangBuilder = {}

local function visualPart(className: string, name: string, size: Vector3, color: Color3): BasePart
	local p = Instance.new(className) :: BasePart
	p.Name = name
	p.Size = size
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- Extra visual layers per element. Each receives the model, its hub and the look.
local EFFECTS: { [string]: (Model, BasePart, BoomerangLook) -> () } = {
	None = function() end,
}

-- Unit direction of arm `side` (+1 / -1), pointing from the elbow outward.
local function armDirection(side: number): Vector3
	local half = math.rad(Config.BoomerangShape.ArmAngleDegrees / 2)
	return Vector3.new(side * math.sin(half), 0, -math.cos(half))
end

-- Elbow position relative to the centroid.
local function elbowOffset(): Vector3
	local shape = Config.BoomerangShape
	local half = math.rad(shape.ArmAngleDegrees / 2)
	return Vector3.new(0, 0, math.cos(half) * shape.ArmLength / 2)
end

-- Half the tip-to-tip span (for laying out things that hang under it).
function BoomerangBuilder.radius(): number
	local shape = Config.BoomerangShape
	return shape.ArmLength * math.sin(math.rad(shape.ArmAngleDegrees / 2))
end

function BoomerangBuilder.lookFor(boomerangId: string): BoomerangLook
	for _, def in Config.Boomerangs do
		if def.Id == boomerangId then
			return def.Look
		end
	end
	warn("[BoomerangBuilder] unknown boomerang", boomerangId)
	return Config.Boomerangs[1].Look
end

function BoomerangBuilder.build(look: BoomerangLook, name: string?): Model
	local shape = Config.BoomerangShape
	local model = Instance.new("Model")
	model.Name = name or "Boomerang"

	local hub = visualPart("Part", "Hub", Vector3.one * 0.1, look.BodyColor)
	hub.Transparency = 1
	hub.Parent = model
	model.PrimaryPart = hub

	local elbow = elbowOffset()
	for _, side in { 1, -1 } do
		local dir = armDirection(side)
		local center = elbow + dir * (shape.ArmLength / 2)
		-- A WedgePart's tip is at its local -Z and its slope rises toward +Z.
		-- Point -Z along the arm and roll it 90 degrees so the triangle lies
		-- flat: full width at the elbow, a sharp point at the tip. Opposite rolls
		-- mirror the two blades.
		local cf = CFrame.lookAt(center, center + dir) * CFrame.Angles(0, 0, side * math.pi / 2)
		local blade = visualPart(
			"WedgePart",
			"Blade",
			Vector3.new(shape.Thickness, shape.ArmWidth, shape.ArmLength),
			look.BodyColor
		)
		blade.Material = look.BodyMaterial
		blade.Reflectance = look.BodyReflectance
		blade.CFrame = cf
		blade.Parent = model

		-- Neon strip along the blade's straight edge (the wedge's bottom face),
		-- itself a thin wedge so it tapers into the same sharp tip.
		local edge = visualPart(
			"WedgePart",
			"Edge",
			Vector3.new(shape.Thickness + shape.EdgeProud, shape.EdgeWidth, shape.ArmLength),
			look.EdgeColor
		)
		edge.Material = Enum.Material.Neon
		edge.CFrame = cf * CFrame.new(0, -shape.ArmWidth / 2 + shape.EdgeWidth / 2, 0)
		edge.Parent = model
	end

	local hubDisc = visualPart(
		"Part",
		"Elbow",
		Vector3.new(shape.Thickness * 1.3, shape.ElbowSize, shape.ElbowSize),
		look.BodyColor
	)
	hubDisc.Shape = Enum.PartType.Cylinder
	hubDisc.Material = look.BodyMaterial
	hubDisc.Reflectance = look.BodyReflectance
	hubDisc.CFrame = CFrame.new(elbow) * CFrame.Angles(0, 0, math.pi / 2)
	hubDisc.Parent = model

	local core = visualPart("Part", "Core", Vector3.one * shape.CoreSize, look.EdgeColor)
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.Neon
	core.CFrame = CFrame.new(elbow)
	core.Parent = model

	if look.LightRange > 0 then
		local light = Instance.new("PointLight")
		light.Color = look.EdgeColor
		light.Range = look.LightRange
		light.Brightness = look.LightBrightness
		light.Parent = hub
	end

	local effect = EFFECTS[look.Effect]
	if effect then
		effect(model, hub, look)
	else
		warn("[BoomerangBuilder] no effect builder for", look.Effect)
	end
	return model
end

return BoomerangBuilder
