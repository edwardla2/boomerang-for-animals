--!strict
-- An owned animal's model: voxel art (or a placeholder box) at its size scale
-- with its mutation look. Used by the pen tower (server), the catch reveal,
-- hotbar and My Animals icons (client). Pivot = body centre, faces -Z.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local VoxelArt = require(script.Parent.VoxelArt)
local VoxelBuilder = require(script.Parent.VoxelBuilder)

local AnimalLook = {}

local function placeholder(def: Types.AnimalDef): Model
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = def.Size
	root.Color = def.Color
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Material = Enum.Material.SmoothPlastic
	root.Parent = model
	model.PrimaryPart = root
	return model
end

-- Plain voxel model at scale 1.
function AnimalLook.base(def: Types.AnimalDef): Model
	local art = VoxelArt.Animals[def.Id]
	local model = if art
		then VoxelBuilder.build(art, VoxelBuilder.unitFor(art, Config.AnimalStyle.VoxelUnit), def.Id)
		else placeholder(def)
	model.Name = def.Id
	return model
end

local function hueAt(t: number): Color3
	return Color3.fromHSV(t % 1, 0.75, 1)
end

-- Re-skins a model for a mutation (Gold, Diamond, Rainbow; Normal = unchanged).
function AnimalLook.applyMutation(model: Model, mutation: string)
	if mutation == "Normal" or mutation == "" then
		return
	end
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, d)
		end
	end
	local minY, maxY = math.huge, -math.huge
	for _, p in parts do
		minY = math.min(minY, p.Position.Y)
		maxY = math.max(maxY, p.Position.Y)
	end
	for _, p in parts do
		local h, _, v = p.Color:ToHSV()
		if mutation == "Gold" then
			p.Color = Color3.fromHSV(0.12, 0.75, math.clamp(0.55 + v * 0.45, 0, 1))
			p.Material = Enum.Material.Metal
			p.Reflectance = 0.25
		elseif mutation == "Diamond" then
			p.Color = Color3.fromHSV(0.52, 0.45, math.clamp(0.7 + v * 0.3, 0, 1))
			p.Material = Enum.Material.Glass
			p.Reflectance = 0.2
			p.Transparency = math.max(p.Transparency, 0.15)
		elseif mutation == "Rainbow" then
			local t = (p.Position.Y - minY) / math.max(maxY - minY, 1e-3)
			p.Color = hueAt(t * 0.85 + h * 0.15)
			p.Material = Enum.Material.Neon
		end
	end
	local root = model.PrimaryPart
	if root and (mutation == "Diamond" or mutation == "Rainbow") then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "MutationSparkles"
		sparkles.Rate = 6
		sparkles.Lifetime = NumberRange.new(0.6, 1)
		sparkles.Speed = NumberRange.new(0.5, 1.5)
		sparkles.Size = NumberSequence.new(0.25, 0)
		sparkles.LightEmission = 1
		sparkles.Color = ColorSequence.new(Config.Mutations[mutation].Color)
		sparkles.Parent = root
	end
end

-- Full owned look: base model, size scale, mutation.
function AnimalLook.build(def: Types.AnimalDef, size: string, mutation: string): Model
	local model = AnimalLook.base(def)
	AnimalLook.applyMutation(model, mutation)
	local scale = (Config.Sizes[size] or Config.Sizes.Normal).Scale
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
	return model
end

-- Model extents at its current scale.
function AnimalLook.extents(def: Types.AnimalDef, size: string): Vector3
	return def.Size * (Config.Sizes[size] or Config.Sizes.Normal).Scale
end

return AnimalLook
