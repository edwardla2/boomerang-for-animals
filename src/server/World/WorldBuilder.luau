--!strict
-- Builds the voxel / brick world from Config at server start: checkerboard
-- ground, and per plot a throwing platform, a pen and a wide field of zone bands.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local WorldBuilder = {}

export type PlotParts = {
	Model: Model,
	Platform: BasePart,
	PenFloor: BasePart,
	SpawnCFrame: CFrame,
	OwnerLabel: TextLabel,
}

-- Every world block is a studded brick: a tiled stud Texture on its top face.
local function part(props: { [string]: any }): Part
	local s = Config.WorldStyle
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = s.BlockMaterial
	for k, v in props do
		(p :: any)[k] = v
	end
	local studs = Instance.new("Texture")
	studs.Name = "Studs"
	studs.Texture = s.StudTexture
	studs.Face = Enum.NormalId.Top
	studs.StudsPerTileU = s.StudSize
	studs.StudsPerTileV = s.StudSize
	studs.Transparency = s.StudTransparency
	studs.Parent = p
	return p
end

local function textLabel(text: string, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Config.UI.HeadingFont
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.UI.OutlineColor
	stroke.Thickness = Config.WorldStyle.SignStrokeThickness
	stroke.Parent = label
	return label
end

local function fieldDepth(): number
	return Layout.zoneEnd(Config.World.ZoneCount)
end

-- Checkerboard ground: one slab in colour A, raised B tiles on alternate cells.
local function buildGround(parent: Instance)
	local w, s = Config.World, Config.WorldStyle
	local tile = s.GroundTileSize
	local minX = Layout.plotOrigin(1).X - w.PlotSpacing / 2 - s.GroundMargin
	local maxX = Layout.plotOrigin(w.PlotCount).X + w.PlotSpacing / 2 + s.GroundMargin
	local backZ = w.OriginZ - w.PlatformSize.Z - w.PenGap - w.PenSize.Z - s.GroundMargin
	local frontZ = w.OriginZ + fieldDepth() + s.GroundMargin
	-- Snap to whole tiles so the pattern has no slivers.
	local nx = math.ceil((maxX - minX) / tile)
	local nz = math.ceil((frontZ - backZ) / tile)
	local top = w.GroundY - s.GroundDrop
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = parent
	part({
		Name = "GroundSlab",
		Size = Vector3.new(nx * tile, w.GroundThickness, nz * tile),
		Position = Vector3.new(minX + nx * tile / 2, top - w.GroundThickness / 2, backZ + nz * tile / 2),
		Color = s.GroundTileA,
		Parent = ground,
	})
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			if (ix + iz) % 2 == 1 then
				part({
					Name = "GroundTile",
					Size = Vector3.new(tile, s.GroundTileRaise * 2, tile),
					Position = Vector3.new(minX + (ix + 0.5) * tile, top, backZ + (iz + 0.5) * tile),
					Color = s.GroundTileB,
					CanCollide = false,
					Parent = ground,
				})
			end
		end
	end
end

-- One plot's field: a checkerboard band per zone (own palette), brick walls
-- down both sides (these divide neighbouring fields), and a sign per band.
local function buildField(plotIndex: number, parent: Instance)
	local w, s = Config.World, Config.WorldStyle
	local origin = Layout.plotOrigin(plotIndex)
	local tile = s.TileSize
	local across = math.floor(w.FieldWidth / tile + 0.5)

	for zoneIndex = 1, w.ZoneCount do
		local zone = Config.Zones[zoneIndex]
		local palette = zone.Palette
		local z0, z1 = Layout.zoneStart(zoneIndex), Layout.zoneEnd(zoneIndex)
		local folder = Instance.new("Folder")
		folder.Name = zone.Id
		folder.Parent = parent

		-- Checkerboard tiles.
		local deep = math.floor((z1 - z0) / tile + 0.5)
		for ix = 0, across - 1 do
			for iz = 0, deep - 1 do
				part({
					Name = "Tile",
					Size = Vector3.new(tile, s.StripThickness, tile),
					Position = origin + Vector3.new(
						-w.FieldWidth / 2 + (ix + 0.5) * tile,
						-s.StripThickness / 2,
						z0 + (iz + 0.5) * tile
					),
					Color = if (ix + iz) % 2 == 0 then palette.TileA else palette.TileB,
					Parent = folder,
				})
			end
		end

		-- Side walls for this band, in the zone's colour.
		for _, side in { -1, 1 } do
			part({
				Name = "Wall",
				Size = Vector3.new(w.FieldEdgeWidth, w.FieldEdgeHeight, z1 - z0),
				Position = origin + Vector3.new(
					side * (w.FieldWidth / 2 + w.FieldEdgeWidth / 2),
					w.FieldEdgeHeight / 2,
					(z0 + z1) / 2
				),
				Color = palette.Rail,
				Parent = folder,
			})
		end

		-- Band sign at the near edge, just outside the left wall, facing the platform (-Z).
		local sign = part({
			Name = "Sign",
			Size = s.SignSize,
			Position = origin
				+ Vector3.new(-w.FieldWidth / 2 - w.FieldEdgeWidth - s.SignSize.X / 2, w.ZoneSignHeight, z0),
			Color = palette.Sign,
			CanCollide = false,
			Parent = folder,
		})
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.Parent = sign
		textLabel(string.upper(zone.DisplayName), palette.SignText).Parent = gui
	end

	-- Lead-in strip between the platform and the first band.
	if w.FieldStartGap > 0 then
		part({
			Name = "LeadIn",
			Size = Vector3.new(w.FieldWidth, s.StripThickness, w.FieldStartGap),
			Position = origin + Vector3.new(0, -s.StripThickness / 2, w.FieldStartGap / 2),
			Color = Config.Zones[1].Palette.TileA,
			Parent = parent,
		})
	end
end

local function applyLighting()
	local s = Config.WorldStyle
	local cc = Lighting:FindFirstChild("ToyColor") or Instance.new("ColorCorrectionEffect")
	assert(cc:IsA("ColorCorrectionEffect"))
	cc.Name = "ToyColor"
	cc.Saturation = s.Saturation
	cc.Contrast = s.Contrast
	cc.Parent = Lighting
end

local function buildPen(origin: Vector3, parent: Instance): BasePart
	local w, s = Config.World, Config.WorldStyle
	local centerZ = origin.Z - w.PlatformSize.Z - w.PenGap - w.PenSize.Z / 2
	local floor = part({
		Name = "PenFloor",
		Size = w.PenSize,
		Position = Vector3.new(origin.X, w.GroundY + w.PenSize.Y / 2 - s.GroundDrop, centerZ),
		Color = s.PenFloorColor,
		Parent = parent,
	})
	local h, t = s.PenFenceHeight, s.PenFenceThickness
	local fenceY = w.GroundY + h / 2
	local hx, hz = w.PenSize.X / 2, w.PenSize.Z / 2
	local fences = {
		{ Vector3.new(w.PenSize.X, h, t), Vector3.new(0, 0, -hz) },
		{ Vector3.new(w.PenSize.X, h, t), Vector3.new(0, 0, hz) },
		{ Vector3.new(t, h, w.PenSize.Z), Vector3.new(-hx, 0, 0) },
		{ Vector3.new(t, h, w.PenSize.Z), Vector3.new(hx, 0, 0) },
	}
	for _, f in fences do
		part({
			Name = "Fence",
			Size = f[1],
			Position = Vector3.new(origin.X, fenceY, centerZ) + f[2],
			Color = s.PenFenceColor,
			Parent = parent,
		})
	end
	return floor
end

-- Throwing spot: a white pad with a glowing ring and a floating THROW label.
local function buildThrowSpot(plotIndex: number, parent: Instance)
	local tm = Config.ThrowMode
	local spot = Layout.throwSpot(plotIndex)
	local diameter = tm.SpotRadius * 2
	local function disc(name: string, d: number, y: number, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(tm.SpotThickness, d, d)
		p.CFrame = CFrame.new(spot.Position + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = parent
		return p
	end
	disc("ThrowSpotRing", diameter, tm.SpotThickness / 2, tm.SpotRingColor, Enum.Material.Neon)
	disc(
		"ThrowSpot",
		diameter - tm.SpotRingWidth * 2,
		tm.SpotThickness / 2 + 0.02,
		tm.SpotColor,
		Enum.Material.SmoothPlastic
	)

	-- Floating label on its own invisible anchor (the discs are rotated).
	local anchor = Instance.new("Part")
	anchor.Name = "SpotLabelAnchor"
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(spot.Position + Vector3.new(0, tm.SpotLabelHeight, 0))
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = parent
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "SpotLabel"
	billboard.Size = tm.SpotLabelSize
	billboard.MaxDistance = tm.SpotLabelMaxDistance
	billboard.LightInfluence = 0
	billboard.Parent = anchor
	textLabel(tm.SpotLabelText, tm.SpotRingColor).Parent = billboard
end

local function buildPlot(plotIndex: number, parent: Instance): PlotParts
	local w, s = Config.World, Config.WorldStyle
	local origin = Layout.plotOrigin(plotIndex)

	local model = Instance.new("Model")
	model.Name = "Plot" .. plotIndex

	local platform = part({
		Name = "Platform",
		Size = w.PlatformSize,
		Position = origin + Vector3.new(0, w.PlatformSize.Y / 2, -w.PlatformSize.Z / 2),
		Color = s.PlatformColor,
		Parent = model,
	})

	local penFloor = buildPen(origin, model)
	buildThrowSpot(plotIndex, model)

	-- Where characters appear: above the platform, facing the field (+Z).
	local spawnTop = platform.Position + Vector3.new(0, platform.Size.Y / 2 + s.SpawnHeightAbovePlatform, 0)
	local spawnCFrame = CFrame.lookAt(spawnTop, spawnTop + Vector3.zAxis)

	local field = Instance.new("Folder")
	field.Name = "Field"
	field.Parent = model
	buildField(plotIndex, field)

	-- Owner name floating over the pen.
	local anchor = part({
		Name = "OwnerSign",
		Size = Vector3.one,
		Position = penFloor.Position + Vector3.new(0, s.OwnerSignHeight, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	local billboard = Instance.new("BillboardGui")
	billboard.Size = s.OwnerSignSize
	billboard.AlwaysOnTop = false
	billboard.Parent = anchor
	local label = textLabel("", Config.UI.TextColor)
	label.Parent = billboard

	model.PrimaryPart = platform
	model.Parent = parent
	return {
		Model = model,
		Platform = platform,
		PenFloor = penFloor,
		SpawnCFrame = spawnCFrame,
		OwnerLabel = label,
	}
end

-- Removes the default template baseplate/spawn so the code-built world is the only ground.
local function removeTemplateParts()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local existing = Workspace:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end
end

function WorldBuilder.build(): { PlotParts }
	removeTemplateParts()
	applyLighting()
	local world = Instance.new("Folder")
	world.Name = "World"
	buildGround(world)
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = world
	local plots = {}
	for i = 1, Config.World.PlotCount do
		plots[i] = buildPlot(i, plotsFolder)
	end
	world.Parent = Workspace
	return plots
end

return WorldBuilder
