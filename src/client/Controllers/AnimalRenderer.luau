--!strict
-- Draws every field animal from its replicated AnimalPath inputs. Positions are
-- computed locally each frame from server time, so movement is smooth and
-- matches the server's hit tests exactly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Layout = require(ReplicatedStorage.Shared.Layout)
local AnimalPath = require(ReplicatedStorage.Shared.AnimalPath)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local VoxelArt = require(ReplicatedStorage.Shared.VoxelArt)
local VoxelBuilder = require(ReplicatedStorage.Shared.VoxelBuilder)

type Tag = {
	Billboard: BillboardGui,
	Offset: Vector3, -- StudsOffsetWorldSpace (tag anchor above the body centre)
	Chip: TextLabel,
	Name: TextLabel,
	Strokes: { UIStroke },
	Shift: number, -- px pushed up to avoid overlapping other tags (smoothed)
	Transparency: number, -- current fade (smoothed)
}

type Entry = {
	Def: Types.AnimalDef,
	Path: Types.AnimalPath,
	Model: Model,
	Source: Configuration,
	Shown: boolean,
	Tag: Tag?,
}

local AnimalRenderer = {}

local entries: { [string]: Entry } = {}
local container: Folder
local focusPoint: Vector3? = nil -- target circle while aiming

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

local function outline(parent: Instance, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.UI.OutlineColor
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = parent
	return stroke
end

-- Floating rarity chip (RARE / EPIC / LEGENDARY) with the name under it.
local function addTag(def: Types.AnimalDef, root: BasePart, color: Color3): Tag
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
	local chipText = outline(chip, style.TagStrokeThickness - 1)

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
	local nameText = outline(name, style.TagStrokeThickness - 1)
	return {
		Billboard = billboard,
		Offset = billboard.StudsOffsetWorldSpace,
		Chip = chip,
		Name = name,
		Strokes = { border, chipText, nameText },
		Shift = 0,
		Transparency = 0,
	}
end

-- Tag built into each model (weak keys: forgotten when the model is collected).
local modelTags: { [Model]: Tag } = setmetatable({}, { __mode = "k" }) :: any

local function setTagTransparency(tag: Tag, transparency: number)
	tag.Transparency = transparency
	tag.Chip.BackgroundTransparency = transparency
	tag.Chip.TextTransparency = transparency
	tag.Name.TextTransparency = transparency
	for _, stroke in tag.Strokes do
		stroke.Transparency = transparency
	end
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
		modelTags[model] = addTag(def, root, rarity.GlowColor or Config.UI.TextColor)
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
	local model = AnimalRenderer.buildModel(def)
	entries[source.Name] = {
		Def = def,
		Path = AnimalPath.new(plot, zone, speed, seed, spawnTime),
		Model = model,
		Source = source,
		Shown = false,
		Tag = modelTags[model],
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
	local tag = entry.Tag
	if tag then
		-- The carried animal's tag goes back to its plain, fully visible look.
		tag.Billboard.SizeOffset = Vector2.zero
		setTagTransparency(tag, 0)
	end
	return entry.Model
end

-- Point the player is aiming at (nil when not aiming). Tags near it stay fully visible.
function AnimalRenderer.setFocus(point: Vector3?)
	focusPoint = point
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

type Placed = { X: number, Y: number }

-- Fade far tags (unless near the aim), then stack tags that overlap on screen:
-- fully visible tags first, nearest first; each later tag is pushed up above
-- any already-placed tag it would overlap.
local function updateTags(dt: number)
	local style = Config.AnimalStyle
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local plotIndex = Players.LocalPlayer:GetAttribute("PlotIndex")
	local home = if typeof(plotIndex) == "number" then Layout.launchPoint(plotIndex) else nil
	local fadeK = 1 - math.exp(-style.TagFadeSmoothing * dt)
	local slideK = 1 - math.exp(-style.TagStackSmoothing * dt)

	type Candidate = { Tag: Tag, X: number, Y: number, Depth: number, Faded: boolean }
	local candidates: { Candidate } = {}
	for _, entry in entries do
		local tag = entry.Tag
		if not tag or not entry.Shown then
			continue
		end
		local root = entry.Model.PrimaryPart
		if not root then
			continue
		end
		local pos = root.Position
		local near = home ~= nil and flatDistance(pos, home) <= style.TagNearDistance
		local focused = focusPoint ~= nil and flatDistance(pos, focusPoint) <= style.TagFocusRadius
		local faded = not (near or focused)
		local goal = if faded then style.TagFadedTransparency else 0
		local transparency = tag.Transparency + (goal - tag.Transparency) * fadeK
		if math.abs(transparency - tag.Transparency) > 1e-3 then
			setTagTransparency(tag, transparency)
		end

		local screen, onScreen = camera:WorldToViewportPoint(pos + tag.Offset)
		if onScreen and screen.Z <= style.TagMaxDistance then
			table.insert(candidates, { Tag = tag, X = screen.X, Y = screen.Y, Depth = screen.Z, Faded = faded })
		else
			tag.Shift = 0
		end
	end
	table.sort(candidates, function(a, b)
		if a.Faded ~= b.Faded then
			return not a.Faded
		end
		return a.Depth < b.Depth
	end)

	local width = style.TagSize.X.Offset * style.TagOverlapWidth
	local height = style.TagSize.Y.Offset
	local step = height + style.TagStackGap
	local placed: { Placed } = {}
	for _, c in candidates do
		local y = c.Y
		for _ = 1, style.TagStackMaxSteps do
			local moved = false
			for _, p in placed do
				if math.abs(c.X - p.X) < width and math.abs(y - p.Y) < step then
					y = p.Y - step
					moved = true
				end
			end
			if not moved then
				break
			end
		end
		table.insert(placed, { X = c.X, Y = y })
		local tag = c.Tag
		tag.Shift += ((c.Y - y) - tag.Shift) * slideK
		tag.Billboard.SizeOffset = Vector2.new(0, tag.Shift / height)
	end
end

local function render(dt: number)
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
	updateTags(dt)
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
