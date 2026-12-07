--!strict
-- Draws every lane animal from its replicated AnimalPath inputs. Positions are
-- computed locally each frame from server time, so movement is smooth and
-- matches the server's hit tests exactly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local AnimalPath = require(ReplicatedStorage.Shared.AnimalPath)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)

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

-- Placeholder model: body box, head cube, name label, rarity ring/sparkles.
-- Pivot is the body centre; the model faces its -Z (LookVector).
function AnimalRenderer.buildModel(def: Types.AnimalDef): Model
	local style = Config.AnimalStyle
	local rarity = Config.Rarities[def.Rarity]
	local model = Instance.new("Model")
	model.Name = def.Id

	local body = basePart("Body", def.Size, def.Color)
	body.CFrame = CFrame.identity
	body.Parent = model

	local headEdge = math.min(def.Size.X, def.Size.Y) * style.HeadScale
	local head = basePart("Head", Vector3.one * headEdge, def.Color)
	head.CFrame = CFrame.new(0, def.Size.Y / 2, -def.Size.Z / 2)
	head.Parent = model

	if rarity.GlowColor then
		local diameter = math.max(def.Size.X, def.Size.Z) + style.RingPadding
		local ring = basePart("Ring", Vector3.new(style.RingThickness, diameter, diameter), rarity.GlowColor)
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.CFrame = CFrame.new(0, -def.Size.Y / 2 + style.RingThickness / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Parent = model
	end

	if rarity.Particles then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Rate = style.LegendarySparkleRate
		sparkles.Color = ColorSequence.new(rarity.GlowColor or Color3.new(1, 1, 1))
		sparkles.LightEmission = 1
		sparkles.Parent = body
	end

	if not AnimalRenderer.hasLabel(def) then
		model.PrimaryPart = body
		return model
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Size = style.LabelSize
	billboard.StudsOffsetWorldSpace = Vector3.new(0, def.Size.Y / 2 + style.LabelHeight, 0)
	billboard.MaxDistance = style.LabelMaxDistance
	billboard.Parent = body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = def.DisplayName
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = rarity.GlowColor or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard

	model.PrimaryPart = body
	return model
end

local function rarityRank(rarity: string): number
	return table.find(Config.RarityOrder, rarity :: any) or 0
end

-- Name labels only from AnimalStyle.LabelMinRarity up; lower rarities rely on the glow.
function AnimalRenderer.hasLabel(def: Types.AnimalDef): boolean
	return rarityRank(def.Rarity) >= rarityRank(Config.AnimalStyle.LabelMinRarity)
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
