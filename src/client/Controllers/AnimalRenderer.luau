--!strict
-- Draws every field animal from its replicated AnimalPath inputs. Positions are
-- computed locally each frame from server time, so movement is smooth and
-- matches the server's hit tests exactly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local AnimalPath = require(ReplicatedStorage.Shared.AnimalPath)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local VoxelArt = require(ReplicatedStorage.Shared.VoxelArt)
local VoxelBuilder = require(ReplicatedStorage.Shared.VoxelBuilder)

type Entry = {
	Def: Types.AnimalDef,
	Path: Types.AnimalPath,
	Model: Model,
	Source: Configuration,
	Shown: boolean,
}

local AnimalRenderer = {}

local entries: { [string]: Entry } = {}
local container: Folder

local function basePart(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- Placeholder for animals without voxel art yet: body box + head cube,
-- welded to an invisible Root at the body centre.
local function placeholderModel(def: Types.AnimalDef): Model
	local style = Config.AnimalStyle
	local model = Instance.new("Model")
	local root = basePart("Root", Vector3.one * 0.2, def.Color)
	root.Transparency = 1
	root.Parent = model
	local body = basePart("Body", def.Size, def.Color)
	body.Parent = model
	local headEdge = math.min(def.Size.X, def.Size.Y) * style.HeadScale
	local head = basePart("Head", Vector3.one * headEdge, def.Color)
	head.CFrame = CFrame.new(0, def.Size.Y / 2, -def.Size.Z / 2)
	head.Parent = model
	model.PrimaryPart = root
	return model
end

local function outline(parent: Instance, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.UI.OutlineColor
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = parent
end

-- Floating rarity chip (RARE / EPIC / LEGENDARY) with the name under it.
local function addTag(def: Types.AnimalDef, root: BasePart, color: Color3)
	local style = Config.AnimalStyle
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "RarityTag"
	billboard.Size = style.TagSize
	billboard.StudsOffsetWorldSpace = Vector3.new(0, def.Size.Y / 2 + style.TagHeight, 0)
	billboard.MaxDistance = style.TagMaxDistance
	billboard.LightInfluence = 0
	billboard.Parent = root

	local chip = Instance.new("TextLabel")
	chip.Name = "Rarity"
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.fromScale(0.5, 0)
	chip.Size = UDim2.fromScale(0.8, style.TagChipFraction)
	chip.BackgroundColor3 = color
	chip.Text = string.upper(def.Rarity)
	chip.Font = Config.UI.HeadingFont
	chip.TextScaled = true
	chip.TextColor3 = Config.UI.TextColor
	chip.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = chip
	local border = Instance.new("UIStroke")
	border.Color = Config.UI.OutlineColor
	border.Thickness = style.TagStrokeThickness
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Parent = chip
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.12, 0)
	padding.PaddingBottom = UDim.new(0.08, 0)
	padding.Parent = chip
	outline(chip, style.TagStrokeThickness - 1)

	local name = Instance.new("TextLabel")
	name.Name = "AnimalName"
	name.Position = UDim2.fromScale(0, style.TagChipFraction)
	name.Size = UDim2.fromScale(1, 1 - style.TagChipFraction)
	name.BackgroundTransparency = 1
	name.Text = def.DisplayName
	name.Font = Config.UI.HeadingFont
	name.TextScaled = true
	name.TextColor3 = Config.UI.TextColor
	name.Parent = billboard
	outline(name, style.TagStrokeThickness - 1)
end

-- Voxel model (or placeholder) + glow ring (Uncommon+), sparkles (Legendary)
-- and rarity tag (Rare+). Pivot is the body centre; the model faces -Z.
function AnimalRenderer.buildModel(def: Types.AnimalDef): Model
	local style = Config.AnimalStyle
	local rarity = Config.Rarities[def.Rarity]
	local art = VoxelArt.Animals[def.Id]
	local model = if art
		then VoxelBuilder.build(art, VoxelBuilder.unitFor(art, style.VoxelUnit), def.Id)
		else placeholderModel(def)
	model.Name = def.Id
	local root = model.PrimaryPart :: BasePart

	if rarity.GlowColor then
		local diameter = math.max(def.Size.X, def.Size.Z) + style.RingPadding
		local ring = basePart("Ring", Vector3.new(style.RingThickness, diameter, diameter), rarity.GlowColor)
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Transparency = style.RingTransparency
		ring.CastShadow = false
		ring.CFrame = CFrame.new(0, -def.Size.Y / 2 + style.RingThickness / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Parent = model
	end

	if rarity.Particles then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Rate = style.LegendarySparkleRate
		sparkles.Color = ColorSequence.new(rarity.GlowColor or Color3.new(1, 1, 1))
		sparkles.LightEmission = 1
		sparkles.Parent = root
	end

	if AnimalRenderer.hasTag(def) then
		addTag(def, root, rarity.GlowColor or Config.UI.TextColor)
	end
	return model
end

local function rarityRank(rarity: string): number
	return table.find(Config.RarityOrder, rarity :: any) or 0
end

-- Rarity tags only from AnimalStyle.TagMinRarity up; Uncommon relies on its glow.
function AnimalRenderer.hasTag(def: Types.AnimalDef): boolean
	return rarityRank(def.Rarity) >= rarityRank(Config.AnimalStyle.TagMinRarity)
end

local function hopOffset(path: Types.AnimalPath, time: number): number
	local style = Config.AnimalStyle
	local e = time - path.SpawnTime
	return math.abs(math.sin(math.pi * path.Speed * style.HopsPerStud * e)) * style.HopHeight
end

-- World CFrame of the animal's body centre at `time`.
function AnimalRenderer.bodyCFrame(def: Types.AnimalDef, path: Types.AnimalPath, time: number): CFrame
	return AnimalPath.cframeAt(path, time) * CFrame.new(0, def.Size.Y / 2 + hopOffset(path, time), 0)
end

local function add(source: Instance)
	if not source:IsA("Configuration") then
		return
	end
	local kind = source:GetAttribute("Kind")
	local plot = source:GetAttribute("Plot")
	local zone = source:GetAttribute("Zone")
	local seed = source:GetAttribute("Seed")
	local speed = source:GetAttribute("Speed")
	local spawnTime = source:GetAttribute("SpawnTime")
	if
		typeof(kind) ~= "string"
		or typeof(plot) ~= "number"
		or typeof(zone) ~= "number"
		or typeof(seed) ~= "number"
		or typeof(speed) ~= "number"
		or typeof(spawnTime) ~= "number"
	then
		warn("[AnimalRenderer] malformed animal", source:GetFullName())
		return
	end
	local def = AnimalCatalog.get(kind)
	if not def then
		warn("[AnimalRenderer] unknown kind", kind)
		return
	end
	entries[source.Name] = {
		Def = def,
		Path = AnimalPath.new(plot, zone, speed, seed, spawnTime),
		Model = AnimalRenderer.buildModel(def),
		Source = source,
		Shown = false,
	}
end

local function remove(source: Instance)
	local entry = entries[source.Name]
	if entry and entry.Source == source then
		entry.Model:Destroy()
		entries[source.Name] = nil
	end
end

-- Hand an animal's model to someone else (the boomerang carrying it). The
-- renderer stops drawing it. Returns nil if this client never saw it.
function AnimalRenderer.take(animalId: string): Model?
	local entry = entries[animalId]
	if not entry then
		return nil
	end
	entries[animalId] = nil
	return entry.Model
end

local function render()
	local t = Workspace:GetServerTimeNow()
	for _, entry in entries do
		local caughtAt = entry.Source:GetAttribute("CaughtAt")
		local visible = AnimalPath.isActive(entry.Path, t) and not (typeof(caughtAt) == "number" and t >= caughtAt)
		if visible then
			entry.Model:PivotTo(AnimalRenderer.bodyCFrame(entry.Def, entry.Path, t))
			-- Pop in at spawn, shrink away at despawn.
			local e = t - entry.Path.SpawnTime
			local pop = math.clamp(math.min(e, entry.Path.Duration - e) / Config.AnimalStyle.SpawnPopSeconds, 0.05, 1)
			if pop < 1 or entry.Model:GetScale() ~= 1 then
				entry.Model:ScaleTo(pop)
			end
			if not entry.Shown then
				entry.Model.Parent = container
				entry.Shown = true
			end
		elseif entry.Shown then
			entry.Model.Parent = nil
			entry.Shown = false
		end
	end
end

function AnimalRenderer.start()
	local f = Instance.new("Folder")
	f.Name = "ClientAnimals"
	f.Parent = Workspace
	container = f

	local source = ReplicatedStorage:WaitForChild("LaneAnimals")
	source.ChildAdded:Connect(add)
	source.ChildRemoved:Connect(remove)
	for _, child in source:GetChildren() do
		add(child)
	end
	RunService.RenderStepped:Connect(render)
end

return AnimalRenderer
