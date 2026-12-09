--!strict
-- Builds the voxel / brick world from Config at server start: checkerboard
-- ground, and per plot a throwing platform, a pen and a wide field of zone bands.

local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)
local CanyonBuilder = require(script.Parent.CanyonBuilder)
local PlotDecor = require(script.Parent.PlotDecor)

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

-- Registers a world label with the client's overlap resolver (WorldLabels).
local function tagLabel(gui: LayerCollector, kind: string)
	gui:SetAttribute("LabelKind", kind)
	CollectionService:AddTag(gui, Config.WorldLabels.Tag)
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

-- One plot's field: a checkerboard band per zone (own palette) and a ground
-- banner with the zone name at each band's start edge. The canyon cliffs (CanyonBuilder) line both sides.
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

		-- Zone name lying on the grass across the band's start edge: big outlined
		-- text in the zone colour on an invisible carrier part (no dark strip).
		local size = Vector3.new(s.BannerSize.X, s.BannerSize.Y, s.BannerDepths[zoneIndex] or s.BannerSize.Z)
		local center = origin + Vector3.new(0, s.BannerLift, z0 + size.Z / 2)
		local banner = Instance.new("Part")
		banner.Name = "Banner"
		-- A Top-face SurfaceGui lays its text along the part's Z axis, so the strip is
		-- built lengthwise in Z and turned a quarter so the text runs across the field
		-- with its top pointing away from the platform (+Z).
		banner.Size = Vector3.new(size.Z, size.Y, size.X)
		banner.CFrame = CFrame.new(center + Vector3.new(0, 0.01, 0)) * CFrame.Angles(0, math.pi / 2, 0)
		banner.Transparency = 1
		for _, p in { banner } do
			p.Material = Enum.Material.SmoothPlastic
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = folder
		end
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = s.BannerPixelsPerStud
		gui.LightInfluence = 0
		gui.Parent = banner
		local textHeight = size.Z * s.BannerPixelsPerStud * s.BannerTextFill
		local label = UIStyle.worldText(string.upper(zone.DisplayName), palette.SignText, textHeight)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.95, s.BannerTextFill)
		label.Parent = gui
		tagLabel(gui, "Zone")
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

-- Find-or-create a Lighting child of one class under a fixed name (reuses the
-- place's own Bloom/Atmosphere/... so there's never a duplicate).
local function effect<T>(parent: Instance, className: string, name: string): T
	local found = parent:FindFirstChild(name)
	if not (found and found:IsA(className)) then
		found = parent:FindFirstChildOfClass(className :: any)
	end
	local inst = found or Instance.new(className :: any)
	inst.Name = name
	inst.Parent = parent
	return inst :: any
end

local function applyLighting()
	local c = Config.Lighting
	Lighting.ClockTime = c.ClockTime
	Lighting.GeographicLatitude = c.GeographicLatitude
	Lighting.Brightness = c.Brightness
	Lighting.ExposureCompensation = c.ExposureCompensation
	Lighting.Ambient = c.Ambient
	Lighting.OutdoorAmbient = c.OutdoorAmbient
	Lighting.ColorShift_Top = c.ColorShiftTop
	Lighting.ColorShift_Bottom = c.ColorShiftBottom
	Lighting.EnvironmentDiffuseScale = c.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = c.EnvironmentSpecularScale
	Lighting.ShadowSoftness = c.ShadowSoftness
	Lighting.GlobalShadows = true

	local cc: ColorCorrectionEffect = effect(Lighting, "ColorCorrectionEffect", "ToyColor")
	cc.Saturation = c.ColorCorrection.Saturation
	cc.Contrast = c.ColorCorrection.Contrast
	cc.Brightness = c.ColorCorrection.Brightness
	cc.TintColor = c.ColorCorrection.TintColor
	cc.Enabled = true

	local bloom: BloomEffect = effect(Lighting, "BloomEffect", "Bloom")
	bloom.Intensity = c.Bloom.Intensity
	bloom.Size = c.Bloom.Size
	bloom.Threshold = c.Bloom.Threshold

	local rays: SunRaysEffect = effect(Lighting, "SunRaysEffect", "SunRays")
	rays.Intensity = c.SunRays.Intensity
	rays.Spread = c.SunRays.Spread

	local atm: Atmosphere = effect(Lighting, "Atmosphere", "Atmosphere")
	atm.Density = c.Atmosphere.Density
	atm.Offset = c.Atmosphere.Offset
	atm.Color = c.Atmosphere.Color
	atm.Decay = c.Atmosphere.Decay
	atm.Glare = c.Atmosphere.Glare
	atm.Haze = c.Atmosphere.Haze

	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.Enabled = c.DepthOfField
	end

	local clouds: Clouds = effect(workspace.Terrain, "Clouds", "Clouds")
	clouds.Cover = c.Clouds.Cover
	clouds.Density = c.Clouds.Density
	clouds.Color = c.Clouds.Color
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
	UIStyle.worldText(tm.SpotLabelText, tm.SpotRingColor, tm.SpotLabelSize.Y.Offset).Parent = billboard
	tagLabel(billboard, "Spot")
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
	PlotDecor.build(penFloor, platform, model)
	buildThrowSpot(plotIndex, model)

	-- Where characters appear: above the platform, facing the field (+Z).
	local spawnTop = platform.Position + Vector3.new(0, platform.Size.Y / 2 + s.SpawnHeightAbovePlatform, 0)
	local spawnCFrame = CFrame.lookAt(spawnTop, spawnTop + Vector3.zAxis)

	local field = Instance.new("Folder")
	field.Name = "Field"
	field.Parent = model
	buildField(plotIndex, field)

	-- Entrance sign at the pen's front edge beside the path, with the owner's
	-- name floating just above it (only up close; hidden in throw mode).
	local signX = origin.X + s.OwnerSignSide
	local signZ = penFloor.Position.Z + penFloor.Size.Z / 2 - 1
	local board = s.OwnerSignBoard
	local boardY = w.GroundY + s.OwnerSignPostHeight + board.Y / 2
	for _, dx in { -board.X / 2 + 0.6, board.X / 2 - 0.6 } do
		part({
			Name = "OwnerSignPost",
			Size = Vector3.new(0.6, s.OwnerSignPostHeight + board.Y, 0.6),
			Position = Vector3.new(signX + dx, w.GroundY + (s.OwnerSignPostHeight + board.Y) / 2, signZ),
			Color = s.OwnerSignColor,
			Parent = model,
		})
	end
	part({
		Name = "OwnerSignBoard",
		Size = board,
		Position = Vector3.new(signX, boardY, signZ),
		Color = s.OwnerSignColor,
		Parent = model,
	})
	part({
		Name = "OwnerSignFace",
		Size = board - Vector3.new(0.8, 0.8, -0.1),
		Position = Vector3.new(signX, boardY, signZ),
		Color = s.OwnerSignFaceColor,
		Parent = model,
	})
	local anchor = part({
		Name = "OwnerSign",
		Size = Vector3.one,
		Position = Vector3.new(signX, boardY + board.Y / 2 + s.OwnerSignLabelLift, signZ),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	local billboard = Instance.new("BillboardGui")
	billboard.Size = s.OwnerSignSize
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = s.OwnerSignMaxDistance
	billboard.Parent = anchor
	tagLabel(billboard, "Plot")
	local label = UIStyle.worldText("", Config.UIStyle.TextColor, s.OwnerSignSize.Y.Offset)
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
	local canyonParts = CanyonBuilder.build(world)
	print(string.format("[World] canyon: %d parts", canyonParts))
	world.Parent = Workspace
	return plots
end

return WorldBuilder
