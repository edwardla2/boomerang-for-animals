--!strict
-- Every tunable number in the game lives here. Services and controllers read
-- from this module; they must not hard-code gameplay values.

local Types = require(script.Parent.Types)

type ZoneDef = Types.ZoneDef
type RarityDef = Types.RarityDef
type AnimalDef = Types.AnimalDef

local Config = {}

---------------------------------------------------------------------------
-- World layout (studs). Each plot faces +Z onto its own wide field. The
-- "plot origin" is the front edge of the throwing platform, centred on the
-- field. Zones are horizontal bands across the field at increasing distance.
---------------------------------------------------------------------------
local FIELD_WIDTH = 96
local FIELD_GAP = 32 -- open ground between neighbouring fields (never overlap)

Config.World = {
	PlotCount = 6,
	FieldWidth = FIELD_WIDTH,
	FieldGap = FIELD_GAP,
	PlotSpacing = FIELD_WIDTH + FIELD_GAP, -- X distance between neighbouring field centres
	OriginZ = -180, -- world Z of every plot origin
	GroundY = 0,
	GroundThickness = 2,
	FieldStartGap = 8, -- gap between platform front edge and the start of zone 1
	ZoneDepth = 48, -- depth (Z) of each zone band
	ZoneCount = 3, -- zone bands built in the MVP field
	ActiveZoneCount = 1, -- Milestone 1: only the Meadow spawns animals and can be aimed at
	PlatformSize = Vector3.new(24, 2, 14),
	PenSize = Vector3.new(56, 1, 32), -- room for the 3x2 tower, its sign and the plot decor
	PenGap = 4, -- between back of platform and front of pen
}

-- Look of the code-built voxel / brick world (sizes in studs).
-- SurfaceType.Studs doesn't render on these parts, so studs are a tiled
-- Texture (assets/stud.png, uploaded) on every block's top face.
Config.WorldStyle = {
	BlockMaterial = Enum.Material.SmoothPlastic,
	StudTexture = "rbxassetid://137443881193431",
	StudSize = 0.5, -- studs per stud-bump tile edge (small, fine texture; was 2)
	StudTransparency = 0, -- texture alpha already holds the shading
	TileSize = 8, -- field checkerboard tile edge (must divide FieldWidth and ZoneDepth)
	GroundTileSize = 16, -- checkerboard outside the fields
	GroundTileA = Color3.fromRGB(70, 175, 70),
	GroundTileB = Color3.fromRGB(88, 192, 84),
	GroundMargin = 40, -- ground extends this far past the outermost plots and field ends
	GroundDrop = 0.05, -- ground top sits this far below field tiles (avoids z-fighting)
	GroundTileRaise = 0.02, -- B tiles sit this far above the ground slab
	StripThickness = 1,
	PlatformColor = Color3.fromRGB(255, 150, 35),
	PenFloorColor = Color3.fromRGB(255, 215, 110),
	-- Zone ground banner: a flat strip lying across each band's start edge with the
	-- zone name on it (on the ground, so it never collides with HUD elements)
	BannerSize = Vector3.new(88, 0.2, 9), -- X across the field, Z into the band (zone 1)
	BannerDepths = { 9, 18, 26 }, -- Z depth per zone: far banners are deeper so they stay readable
	BannerLift = 0.03, -- above the field tiles (avoids z-fighting)
	BannerPixelsPerStud = 14, -- SurfaceGui resolution of the banner text (sets its outline weight)
	BannerTextFill = 0.82, -- text height as a fraction of the strip depth
	-- Entrance sign at the pen's front edge beside the path; the owner's name floats just above it.
	OwnerSignBoard = Vector3.new(9, 2.4, 0.6),
	OwnerSignPostHeight = 2.6, -- board bottom above the ground
	OwnerSignSide = 7, -- studs right of the path centre
	OwnerSignColor = Color3.fromRGB(150, 95, 50),
	OwnerSignFaceColor = Color3.fromRGB(230, 170, 60),
	OwnerSignLabelLift = 1.6, -- studs above the board top
	OwnerSignSize = UDim2.fromOffset(200, 40),
	OwnerSignMaxDistance = 70, -- only readable near the plot
	SpawnHeightAbovePlatform = 3,
}

---------------------------------------------------------------------------
-- Lighting: bright, saturated, glowy (Snipe-like). Applied by WorldBuilder on
-- the server so it replicates. Lighting.Technology = Future is set in
-- default.project.json (scripts can't set it).
---------------------------------------------------------------------------
Config.Lighting = {
	ClockTime = 13.2, -- high, slightly afternoon sun
	GeographicLatitude = 35,
	Brightness = 3.4,
	ExposureCompensation = 0.15,
	Ambient = Color3.fromRGB(120, 130, 160), -- cool fill in shade
	OutdoorAmbient = Color3.fromRGB(150, 165, 200), -- sky-blue bounce
	ColorShiftTop = Color3.fromRGB(255, 235, 200), -- warm sun
	ColorShiftBottom = Color3.fromRGB(110, 140, 200),
	EnvironmentDiffuseScale = 0.6,
	EnvironmentSpecularScale = 0.8,
	ShadowSoftness = 0.15,
	ColorCorrection = {
		Saturation = 0.55,
		Contrast = 0.2,
		Brightness = 0.04,
		TintColor = Color3.fromRGB(255, 250, 240),
	},
	Bloom = { Intensity = 0.8, Size = 30, Threshold = 0.9 }, -- only neon/white glows
	SunRays = { Intensity = 0.05, Spread = 0.6 },
	Atmosphere = { -- light haze; far zones stay readable
		Density = 0.12,
		Offset = 0.05,
		Color = Color3.fromRGB(190, 225, 255),
		Decay = Color3.fromRGB(90, 150, 230),
		Glare = 0.2,
		Haze = 0.4,
	},
	Clouds = { Cover = 0.62, Density = 0.75, Color = Color3.fromRGB(255, 255, 255) },
	DepthOfField = false,
}

---------------------------------------------------------------------------
-- Canyon around each field (SCOPE §16): stepped, checkered voxel cliffs fill
-- the gap between neighbouring fields (shared by both) and the outer sides.
-- Profile across the gap, from a field edge: Step1 | Step2 | Peak | Step2 | Step1.
-- Decorations sit on the step tops, seeded so every plot looks the same.
---------------------------------------------------------------------------
Config.Canyon = {
	BlockSize = 8, -- checker block edge (Z and Y); must divide every step height
	StepWidths = { 6, 6 }, -- X width of step 1 (at the field edge) and step 2
	StepHeights = { 16, 32 }, -- top of step 1 and step 2
	PeakHeight = 40, -- top of the middle ridge (the rest of the gap)
	OuterPeakWidth = 10, -- ridge width on the outermost sides (no neighbour)
	Seed = 7,
	-- Decoration counts per step top per zone band (scaled by band length / 48)
	DecorPerStep = { 7, 5, 3 }, -- step 1, step 2, peak
	MaxDecorPartsPerWall = 220, -- hard cap per wall (instance budget)
	TrunkColor = Color3.fromRGB(120, 75, 40),
	RockColors = { Color3.fromRGB(150, 150, 160), Color3.fromRGB(120, 120, 132) },
	FlowerColors = {
		Color3.fromRGB(255, 90, 120),
		Color3.fromRGB(255, 230, 70),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(170, 110, 255),
	},
}

-- SignText = zone colour of the band sign's outlined text (no board behind it).
-- Canyon: cliff checker colours, leaf colour, and which decorations this zone
-- uses (weights; kinds are built in CanyonBuilder).
local function zonePalette(
	tileA: Color3,
	tileB: Color3,
	rail: Color3,
	signText: Color3,
	canyon: Types.CanyonPalette
): Types.ZonePalette
	return { TileA = tileA, TileB = tileB, Rail = rail, SignText = signText, Canyon = canyon }
end

Config.Zones = {
	{
		Id = "Meadow",
		DisplayName = "Meadow",
		RangeRequired = 0,
		Palette = zonePalette(
			Color3.fromRGB(120, 220, 70),
			Color3.fromRGB(150, 238, 95),
			Color3.fromRGB(255, 255, 255),
			Color3.fromRGB(150, 250, 90),
			{
				CliffA = Color3.fromRGB(105, 200, 75),
				CliffB = Color3.fromRGB(85, 175, 60),
				Leaf = Color3.fromRGB(70, 190, 60),
				Leaf2 = Color3.fromRGB(110, 220, 80),
				Decor = { RoundTree = 3, Bush = 3, Flower = 5, Rock = 1 },
			}
		),
	},
	{
		Id = "Forest",
		DisplayName = "Forest",
		RangeRequired = 1_000,
		Palette = zonePalette(
			Color3.fromRGB(30, 150, 75),
			Color3.fromRGB(45, 175, 95),
			Color3.fromRGB(160, 95, 45),
			Color3.fromRGB(60, 205, 110),
			{
				CliffA = Color3.fromRGB(70, 130, 70),
				CliffB = Color3.fromRGB(55, 110, 58),
				Leaf = Color3.fromRGB(25, 120, 60),
				Leaf2 = Color3.fromRGB(40, 150, 75),
				Decor = { PineTree = 4, Bush = 2, Mushroom = 3, Rock = 2 },
			}
		),
	},
	{
		Id = "Savanna",
		DisplayName = "Savanna",
		RangeRequired = 25_000,
		Palette = zonePalette(
			Color3.fromRGB(250, 195, 60),
			Color3.fromRGB(255, 220, 100),
			Color3.fromRGB(235, 115, 40),
			Color3.fromRGB(255, 190, 45),
			{
				CliffA = Color3.fromRGB(235, 170, 95),
				CliffB = Color3.fromRGB(210, 140, 75),
				Leaf = Color3.fromRGB(120, 170, 50),
				Leaf2 = Color3.fromRGB(60, 160, 70),
				Decor = { AcaciaTree = 3, Cactus = 3, Bush = 1, Rock = 3 },
			}
		),
	},
} :: { ZoneDef }

---------------------------------------------------------------------------
-- Rarity
---------------------------------------------------------------------------
Config.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { Types.Rarity }

Config.Rarities = {
	-- Speed = sideways walk speed (studs/s). Kept slow for now so leading a
	-- target is forgiving; tune up after playtesting.
	Common = { SpawnWeight = 60, Speed = 3, GlowColor = nil, Particles = false },
	Uncommon = { SpawnWeight = 25, Speed = 3.5, GlowColor = Color3.fromRGB(80, 220, 90), Particles = false },
	Rare = { SpawnWeight = 10, Speed = 4.25, GlowColor = Color3.fromRGB(70, 140, 255), Particles = false },
	Epic = { SpawnWeight = 4, Speed = 5, GlowColor = Color3.fromRGB(170, 80, 255), Particles = false },
	Legendary = { SpawnWeight = 1, Speed = 6, GlowColor = Color3.fromRGB(255, 200, 40), Particles = true },
} :: { [string]: RarityDef }

---------------------------------------------------------------------------
-- Animals (GDD §4). Colours and sizes are placeholder-art values.
---------------------------------------------------------------------------
local function animal(
	id: string,
	displayName: string,
	zone: number,
	rarity: Types.Rarity,
	income: number,
	color: Color3,
	size: Vector3
): AnimalDef
	return {
		Id = id,
		DisplayName = displayName,
		Zone = zone,
		Rarity = rarity,
		IncomePerSecond = income,
		Color = color,
		Size = size,
	}
end

local rgb = Color3.fromRGB
local v3 = Vector3.new

Config.Animals = {
	-- Meadow
	-- Size here is a fallback; animals with voxel art derive it from the art.
	animal("Bunny", "Bunny", 1, "Common", 1, rgb(200, 180, 160), v3(2, 2, 2.4)),
	animal("Chicken", "Chicken", 1, "Common", 2, rgb(250, 248, 240), v3(1.8, 2.2, 2)),
	animal("Sheep", "Sheep", 1, "Uncommon", 5, rgb(240, 240, 235), v3(3.4, 3, 4)),
	animal("Pig", "Pig", 1, "Uncommon", 7, rgb(245, 170, 180), v3(3, 2.6, 4)),
	animal("Fox", "Fox", 1, "Rare", 15, rgb(230, 120, 40), v3(2.4, 2.4, 4)),
	animal("Owl", "Owl", 1, "Epic", 40, rgb(150, 110, 70), v3(2, 3, 2)),
	animal("GoldenDeer", "Golden Deer", 1, "Legendary", 150, rgb(240, 200, 80), v3(3, 4.5, 5)),
	-- Forest
	animal("Squirrel", "Squirrel", 2, "Common", 30, rgb(170, 100, 50), v3(1.6, 1.8, 2.4)),
	animal("Hedgehog", "Hedgehog", 2, "Common", 45, rgb(120, 95, 75), v3(2, 1.6, 2.4)),
	animal("Raccoon", "Raccoon", 2, "Uncommon", 100, rgb(130, 130, 135), v3(2.4, 2.2, 3.4)),
	animal("Wolf", "Wolf", 2, "Uncommon", 140, rgb(110, 115, 125), v3(2.6, 3, 5)),
	animal("Bear", "Bear", 2, "Rare", 350, rgb(100, 70, 45), v3(4, 4, 6)),
	animal("Moose", "Moose", 2, "Epic", 900, rgb(90, 65, 45), v3(4, 6, 7)),
	animal("SpiritStag", "Spirit Stag", 2, "Legendary", 3_000, rgb(170, 240, 255), v3(3, 5, 5.5)),
	-- Savanna
	animal("Meerkat", "Meerkat", 3, "Common", 600, rgb(200, 160, 110), v3(1.4, 2.4, 1.6)),
	animal("Zebra", "Zebra", 3, "Common", 900, rgb(235, 235, 235), v3(3, 4.5, 6)),
	animal("Gazelle", "Gazelle", 3, "Uncommon", 2_000, rgb(205, 150, 90), v3(2.4, 3.6, 4.4)),
	animal("Hyena", "Hyena", 3, "Uncommon", 2_800, rgb(165, 140, 100), v3(2.6, 3, 4.6)),
	animal("Giraffe", "Giraffe", 3, "Rare", 7_000, rgb(230, 180, 90), v3(3, 9, 5)),
	animal("Lion", "Lion", 3, "Epic", 18_000, rgb(215, 160, 70), v3(3.4, 3.8, 6)),
	animal("SunElephant", "Sun Elephant", 3, "Legendary", 60_000, rgb(255, 170, 60), v3(6, 7, 9)),
} :: { AnimalDef }

-- Camera snap after each spawn (client), so the view starts looking out over the field.
Config.Camera = {
	SpawnBackDistance = 14,
	SpawnHeight = 7,
	SpawnLookAhead = 20,
	SpawnSettleTimeout = 2, -- seconds to wait for the server to place the character
	SpawnSettleDistance = 4, -- "placed" = within this many studs of the plot's spawn point
}

---------------------------------------------------------------------------
-- Animal spawning and sideways walking (per field band)
---------------------------------------------------------------------------
Config.Spawning = {
	IntervalSeconds = 1.6, -- per active zone, per field
	MaxAnimalsPerZone = 12,
	RowInset = 5, -- walking rows stay this far inside the band's near/far edges
	EdgeMargin = 4, -- animals turn around this far inside the field side walls
	CrossingsMin = 1, -- each animal walks across the field this many times (turning at the edges) ...
	CrossingsMax = 3, -- ... then despawns at an edge
	WobbleAmplitudeMin = 0.3, -- small forward/back weave while walking (studs)
	WobbleAmplitudeMax = 0.6,
	WobbleFrequencyMin = 0.1, -- Hz
	WobbleFrequencyMax = 0.2,
	TurnStuds = 1.5, -- facing swings round over this much walking either side of an edge (visual only)
	PrewarmOnAssign = true, -- fill a new owner's field immediately (backdated spawn times)
	PrewarmSpacingSeconds = 5, -- backdate step between prewarmed animals
	CaughtRemoveDelay = 1, -- seconds after the catch before the server deletes the replica
	TickSeconds = 0.1, -- server spawn/despawn loop interval
}

-- Animal look (client). Meadow animals are voxel models (VoxelArt); others
-- fall back to a placeholder box + head until their art exists (M2).
Config.AnimalStyle = {
	VoxelUnit = 0.5, -- studs per voxel grid unit
	HeadScale = 0.5, -- placeholder head cube edge as a fraction of the smaller body X/Y
	RingThickness = 0.2,
	RingPadding = 0.8, -- glow disc diameter beyond the body footprint
	RingTransparency = 0.55,
	TagMinRarity = "Rare", -- floating RARE / EPIC / LEGENDARY word from here up
	-- Tag size = studs (grows up close) + px (minimum on-screen size far away)
	TagStuds = Vector2.new(5, 1.6),
	TagMinPx = Vector2.new(120, 38),
	TagHeight = 2, -- studs above the body top
	TagMaxDistance = 160,
	-- Declutter: overlapping tags stack upward on screen; far tags fade until aimed at.
	TagStackGap = 4, -- px between stacked tags
	TagOverlapWidth = 0.8, -- fraction of the tag's on-screen width that counts as overlapping sideways
	TagStackMaxSteps = 8, -- most times one tag is pushed up per frame
	TagStackSmoothing = 14, -- per second; how fast a tag slides to its stacked spot
	TagNearDistance = 26, -- tags within this flat distance of your launch point stay fully visible
	TagFocusRadius = 16, -- ... as do tags within this distance of your target circle while aiming
	TagFadedTransparency = 0.45, -- transparency of tags outside both areas (light fade)
	TagFadeSmoothing = 10, -- per second
	HopHeight = 0.35,
	HopsPerStud = 0.35, -- hop rate scales with walking speed
	LegendarySparkleRate = 12,
	SpawnPopSeconds = 0.25, -- scale in on spawn / out on despawn
}

---------------------------------------------------------------------------
-- Throwing (server-validated timeline; shared by server and clients)
---------------------------------------------------------------------------
Config.Throw = {
	CooldownSeconds = 1.2, -- Stick boomerang; per-boomerang values arrive with the shop (M2)
	CooldownToleranceSeconds = 0.05, -- jitter allowance between consecutive throw times
	MaxRewindSeconds = 0.25, -- lag compensation: oldest throw time the server accepts
	LaunchHeight = 5, -- boomerang flight height above field ground (about hand height on the platform)
	-- Short flights keep the lead on sideways animals small (forgiving timing).
	OutboundTimeMin = 0.35, -- flight time to a target at Aim.MinDistance
	OutboundTimeMax = 0.8, -- flight time to a target at Aim.MaxDistance (cap for far throws)
	OutboundEasePower = 1.6, -- >1 = fast release, slowing as it reaches the target
	ReturnTimeMultiplier = 1.0, -- empty return vs. outbound time for the same distance
	CarryReturnTimeMultiplier = 1.8, -- carrying an animal comes back heavier (and slow enough to see it)
	CarryReturnMinSeconds = 1.1, -- a carried return never takes less than this
	CurveWidthRatio = 0.22, -- sideways bulge as a fraction of flight distance
	CurveWidthMin = 3,
	CurveWidthMax = 16,
	ArcHeight = 2.5, -- extra height at the middle of each leg
	MaxInFlightPerPlayer = 3,
}

---------------------------------------------------------------------------
-- Throw mode (GDD §1c): throwing spot, over-the-shoulder camera, prompts.
-- Timings live in Config.Feel.
---------------------------------------------------------------------------
Config.ThrowMode = {
	-- Spot: a pad on the platform's front edge, facing the field
	SpotInset = 3.5, -- pad centre this far behind the platform's front edge
	SpotRadius = 3, -- stand within this flat distance of the centre to get the prompt
	SpotValidationSlack = 2, -- extra distance the server allows (latency)
	SpotMaxHeight = 8, -- root may be at most this far above the pad
	SpotThickness = 0.2,
	SpotColor = Color3.fromRGB(255, 255, 255),
	SpotRingColor = Color3.fromRGB(40, 230, 255),
	SpotRingWidth = 0.5,
	SpotLabelText = "THROW",
	SpotLabelHeight = 7, -- studs above the pad
	SpotLabelSize = UDim2.fromOffset(160, 50),
	SpotLabelMaxDistance = 80,
	-- Throw-mode camera, in the spot's frame (studs). Pick one with Framing.
	--   Right/Up/Back: camera offset from the pad (right of, above, behind)
	--   LookAhead/LookRight: it looks at this ground point in front of the pad
	Framing = "A", -- picked Dec 7 (also used by the entry swoop and the leave swoop)
	Framings = {
		-- A: character lower-left, camera higher and pulled back
		A = { Right = 7, Up = 14, Back = 14, LookAhead = 42, LookRight = 9, FieldOfView = 70 },
		-- B: character centred, camera higher
		B = { Right = 0, Up = 17, Back = 14, LookAhead = 42, LookRight = 0, FieldOfView = 70 },
		-- C: tighter over the shoulder (close to the round-2 view)
		C = { Right = 2.2, Up = 7, Back = 6.5, LookAhead = 28, LookRight = 0, FieldOfView = 70 },
	} :: { [string]: Types.Framing },
	-- Input
	EnterKey = Enum.KeyCode.E,
	LeaveKey = Enum.KeyCode.Q,
	-- Buttons and banner
	ThrowButtonText = "THROW",
	ThrowButtonSize = UDim2.fromOffset(230, 92),
	ThrowButtonBottom = 0.2, -- gap below the button, fraction of screen height
	LeaveButtonText = "LEAVE",
	LeaveButtonSize = UDim2.fromOffset(170, 72),
	LeaveButtonMargin = 24, -- px from the bottom-right corner
	KeyHintSize = UDim2.fromOffset(44, 30), -- the blue key pill on the button's corner (keyboard only)
	PulseScale = 1.06, -- THROW button breathes between 1 and this
	PulseSpeed = 4, -- radians per second
	BannerText = "THROW AN ANIMAL!",
	BannerSize = UDim2.fromScale(0.8, 0.14),
	BannerTopScale = 0.31, -- banner centre, fraction of screen height (below the RANGE bar)
}

---------------------------------------------------------------------------
-- Boomerangs (GDD §6). Shop prices / training / cooldowns arrive in M2; for
-- now each tier carries its look. Every tier builds the same sleek shape
-- (BoomerangShape) in its own look; elemental tiers add an Effect later.
---------------------------------------------------------------------------
Config.BoomerangShape = {
	ArmLength = 1.5, -- studs from the elbow to each tip (span about 2.3 studs: arm's length)
	ArmWidth = 0.55, -- blade width at the elbow, tapering to a sharp tip
	Thickness = 0.12,
	ArmAngleDegrees = 100, -- angle between the two arms
	ElbowSize = 0.5, -- diameter of the elbow hub
	CoreSize = 0.2, -- glowing neon core in the elbow
	EdgeWidth = 0.12, -- neon strip along each blade's straight edge (tapers to the tip)
	EdgeProud = 0.04, -- strip stands this much thicker than the blade so it reads from above and below
}

local STEEL_FANG_LOOK: Types.BoomerangLook = {
	BodyColor = Color3.fromRGB(38, 40, 50),
	BodyMaterial = Enum.Material.Metal,
	BodyReflectance = 0.15,
	EdgeColor = Color3.fromRGB(40, 230, 255),
	TrailColor = Color3.fromRGB(120, 240, 255),
	TrailBrightness = 3,
	LightRange = 7,
	LightBrightness = 2.5,
	Effect = "None",
}

Config.Boomerangs = {
	{ Id = "SteelFang", DisplayName = "Steel Fang", Look = STEEL_FANG_LOOK },
} :: { Types.BoomerangDef }

Config.StarterBoomerang = "SteelFang"

---------------------------------------------------------------------------
-- Aim + timing meter (client input; distances/hit radius also validated on the server)
---------------------------------------------------------------------------
local AIM_FAR_MARGIN = 2 -- farthest target stays this far inside the last active band's far edge

Config.Aim = {
	MinDistance = 12, -- target distance from the launch point at meter 0
	-- Meter max = your reach. M1: the far edge of the active bands (the Meadow).
	-- M2 replaces this with a per-player reach from Range.
	MaxDistance = Config.World.FieldStartGap + Config.World.ZoneDepth * Config.World.ActiveZoneCount - AIM_FAR_MARGIN,
	SweepSeconds = 1.2, -- one sweep, 0 -> max; the meter ping-pongs max -> 0 -> max ...
	SweepShape = "Linear", -- "Linear" (constant speed) or "Sine" (lingers at the ends)
	MaxAngleDegrees = 80, -- aim direction limit either side of straight out over the field
	EdgeMargin = 2, -- target stays this far inside the field side walls
	ValidationTolerance = 0.5, -- server slack on distance/field checks (float noise)
	HitRadius = 6.5, -- generous for now: an animal whose centre is this close to the target on arrival is caught
	-- Target circle
	CircleThickness = 0.15,
	CircleColor = Color3.fromRGB(255, 255, 255),
	CircleTransparency = 0.35,
	-- Dotted path preview (first part of the outbound curve)
	PreviewFraction = 0.45, -- portion of the outbound path shown
	PreviewDotCount = 9,
	PreviewDotSize = 0.6,
	PreviewDotColor = Color3.fromRGB(255, 255, 255),
	PreviewDotTransparency = 0.25,
}

---------------------------------------------------------------------------
-- UI style (SCOPE §10): the standard Roblox simulator look. Every screen and
-- world label goes through UIStyle (src/shared/UIStyle.luau), which reads this.
---------------------------------------------------------------------------
local function buttonColors(top: Color3, bottom: Color3, border: Color3, lip: Color3): Types.ButtonColors
	return { Top = top, Bottom = bottom, Border = border, Lip = lip }
end

Config.UIStyle = {
	-- Text: FredokaOne everywhere, white fill, thick round-jointed black outline, no shadow.
	Font = Enum.Font.FredokaOne,
	TextColor = Color3.fromRGB(255, 255, 255),
	OutlineColor = Color3.fromRGB(10, 10, 14),
	TextStrokeRatio = 0.085, -- outline px per px of rendered text height
	TextStrokeMin = 2.5, -- px (small text)
	TextStrokeMax = 8, -- px (banner-size text)
	ValueColor = Color3.fromRGB(255, 70, 60), -- default value colour in "LABEL: VALUE" pairs
	-- World text (zone signs, rarity tags, spot label): coloured outlined text, no boards.
	WorldStrokeRatio = 0.08,
	WorldStrokeMin = 2.5,
	WorldStrokeMax = 8,
	RarityColors = {
		Rare = Color3.fromRGB(60, 150, 255),
		Epic = Color3.fromRGB(185, 90, 255),
		Legendary = Color3.fromRGB(255, 205, 40),
	} :: { [string]: Color3 },
	-- Buttons: pills with a light-to-dark vertical gradient, darker border and a darker bottom lip.
	Buttons = {
		Primary = buttonColors( -- red
			Color3.fromRGB(255, 95, 85),
			Color3.fromRGB(215, 30, 40),
			Color3.fromRGB(110, 10, 18),
			Color3.fromRGB(140, 15, 25)
		),
		Secondary = buttonColors( -- blue
			Color3.fromRGB(95, 190, 255),
			Color3.fromRGB(30, 110, 235),
			Color3.fromRGB(10, 40, 120),
			Color3.fromRGB(15, 60, 160)
		),
		Shop = buttonColors( -- orange
			Color3.fromRGB(255, 200, 70),
			Color3.fromRGB(245, 130, 20),
			Color3.fromRGB(120, 55, 5),
			Color3.fromRGB(165, 75, 10)
		),
		Index = buttonColors( -- purple
			Color3.fromRGB(200, 130, 255),
			Color3.fromRGB(130, 60, 230),
			Color3.fromRGB(55, 20, 110),
			Color3.fromRGB(80, 30, 150)
		),
		Quests = buttonColors( -- green
			Color3.fromRGB(130, 235, 90),
			Color3.fromRGB(45, 170, 50),
			Color3.fromRGB(15, 80, 20),
			Color3.fromRGB(25, 110, 30)
		),
	} :: { [string]: Types.ButtonColors },
	ButtonCornerRadius = UDim.new(0.5, 0), -- 0.5 of the short side = full pill
	ButtonBorderThickness = 3, -- px
	ButtonLipOffset = 6, -- px the darker lip shows below the face
	ButtonPressScale = 0.94,
	ButtonPressSeconds = 0.06,
	ButtonLabelFill = Vector2.new(0.82, 0.68), -- label size as a fraction of the face
	-- Progress bars (POWER meter, zone progress)
	Bar = {
		TrackColor = Color3.fromRGB(35, 30, 48),
		StrokeThickness = 4, -- px black outline round the track
		CornerRadius = UDim.new(0, 14),
		Padding = 5, -- px between the track edge and the fill
		FillStops = { -- along the track: start -> end
			{ At = 0, Color = Color3.fromRGB(90, 235, 80) }, -- green
			{ At = 0.5, Color = Color3.fromRGB(255, 225, 50) }, -- yellow
			{ At = 1, Color = Color3.fromRGB(255, 70, 55) }, -- red
		} :: { Types.ColorStop },
		CooldownColor = Color3.fromRGB(130, 130, 150),
	},
	-- Badges (first used by the M2/M4 HUD): gradient pill + icon overlapping the left edge
	Badge = {
		Top = Color3.fromRGB(110, 225, 90),
		Bottom = Color3.fromRGB(40, 160, 50),
		IconSize = 1.35, -- icon edge as a multiple of the badge height
		IconOverlap = 0.45, -- fraction of the icon hanging past the left edge
	},
	CountPill = {
		Color = Color3.fromRGB(25, 22, 35),
		Transparency = 0.15,
		PaddingX = 8, -- px
	},
	-- Float-up pop-ups ("+500", banners)
	Popup = {
		RisePixels = 70,
		Seconds = 0.9,
		FadeFrom = 0.55, -- fraction of the lifetime before it starts fading
		PopScale = 1.3, -- starts this big and settles to 1
		PopSeconds = 0.12,
	},
}

---------------------------------------------------------------------------
-- HUD (SCOPE §10, Snipe-style layout). Pulled into M1: values that don't exist
-- yet are placeholders and their buttons pop "Coming soon!". Sizes in px.
---------------------------------------------------------------------------
Config.Hud = {
	Margin = 14, -- px from the screen edges (below the Roblox top bar at the top)
	-- Top-centre: "RANGE: <value>" + "NEXT: <zone>" bar
	RangeTextHeight = 34,
	RangeBarSize = Vector2.new(330, 34),
	RangeBarGap = 4,
	RangeValueColor = Color3.fromRGB(255, 70, 60),
	RangePlaceholder = 0, -- until Range exists (M3)
	-- Bottom-left: cash and $/s badges
	MoneyBadgeSize = Vector2.new(190, 46),
	MoneyBadgeGap = 12,
	MoneyBottomScale = 0.06, -- gap under the lower badge, fraction of screen height
	CashPlaceholder = 0, -- until cash exists (M2)
	IncomePlaceholder = 0,
	CashBadgeTop = Color3.fromRGB(120, 230, 95),
	CashBadgeBottom = Color3.fromRGB(40, 160, 50),
	IncomeBadgeTop = Color3.fromRGB(255, 220, 90),
	IncomeBadgeBottom = Color3.fromRGB(235, 150, 20),
	-- Left side: big square menu buttons (slide off-screen in throw mode)
	MenuButtons = { "Shop", "Index", "Quests" },
	MenuButtonSize = 86,
	MenuButtonGap = 14,
	MenuCenterScale = 0.47, -- stack centre, fraction of screen height
	MenuCornerRadius = UDim.new(0.24, 0),
	MenuIconFill = 0.62, -- icon size as a fraction of the button face
	MenuLabelHeight = 24, -- px; label under the icon, overlapping the bottom edge
	MenuSlideSeconds = 0.3,
	ComingSoonText = "Coming soon!",
	ComingSoonColor = Color3.fromRGB(255, 230, 70),
	ComingSoonSize = Vector2.new(260, 50),
	-- Top-right: Lucky Throw badge + counter
	LuckyBadgeSize = Vector2.new(300, 69), -- 1.5x the other badges
	LuckyBadgeTop = Color3.fromRGB(255, 225, 80),
	LuckyBadgeBottom = Color3.fromRGB(240, 160, 20),
	LuckyText = "LUCKY THROW",
	LuckyCountHeight = 44,
	-- Small screens: the whole HUD scales by viewport height / ReferenceHeight (clamped)
	ReferenceHeight = 720,
	MinScale = 0.55,
	-- Touch devices: cash / $/s sit above the thumbstick zone (about the lower 55% of the
	-- screen's left side), right of the menu column
	TouchMoneyLeft = 110, -- px
	TouchMoneyBottomScale = 0.68, -- badge bottom, fraction of screen height up from the bottom
}

-- Lucky Throw (SCOPE §6). M1 counts real throws; the x5 luck itself lands in M4.
Config.LuckyThrow = {
	Every = 15, -- throws per Lucky Throw
	Attribute = "LuckyThrowProgress", -- player attribute the server keeps (0 .. Every-1)
}

-- Timing meter: big vertical bar on the left of the screen (look in UIStyle.Bar).
Config.Meter = {
	Width = 70, -- px
	-- Sits in the upper-left so it stays clear of the mobile thumbstick (bottom-left).
	TopScale = 0.22, -- bar top, as a fraction of screen height (room for the icon above)
	HeightScale = 0.46, -- bar height as a fraction of screen height
	MinHeight = 140, -- px clamp so it stays readable on small phones
	MaxHeight = 400,
	LeftOffset = 28, -- px from the left edge
	MarkerHeight = 10, -- px; white bar riding the top of the fill
	MarkerOverhang = 10, -- px the marker sticks out each side of the bar
	MarkerColor = Color3.fromRGB(255, 255, 255),
	IconSize = 54, -- px; drawn boomerang icon above the bar
	IconGap = 8, -- px between the icon and the bar top
}

---------------------------------------------------------------------------
-- Feel (client presentation; freeze-frame is also part of the shared timeline)
---------------------------------------------------------------------------
Config.Feel = {
	SpinRevolutionsPerSecond = 7,
	FreezeFrameSeconds = 0.1, -- boomerang holds at the catch point (shared timeline)
	-- Camera follows your boomerang outward on release, then eases back
	CameraFollowWeight = 0.4, -- 0 = keep looking ahead, 1 = look straight at the boomerang
	CameraFollowPush = 9, -- studs the camera glides forward at full weight (scaled by how far out it is)
	CameraFollowInSeconds = 0.2,
	CameraFollowOutSeconds = 0.45, -- after the boomerang turns around
	-- Release (anime): quick push-in, flash, radial speed lines from the screen centre
	PushInDistance = 3, -- studs the camera darts forward on release
	PushInSeconds = 0.07,
	PushHoldSeconds = 0.12,
	PushOutSeconds = 0.35,
	ReleaseFlashColor = Color3.fromRGB(255, 255, 255),
	ReleaseFlashStartTransparency = 0.55,
	ReleaseFlashSeconds = 0.12,
	ReleaseLineCount = 26,
	ReleaseLineSeconds = 0.3,
	ReleaseLineColor = Color3.fromRGB(255, 255, 255),
	ReleaseLineThickness = 5, -- px
	ReleaseLineLength = 0.3, -- fraction of the screen's short side
	ReleaseLineStartRadius = 0.25, -- fraction of the short side, from the screen centre
	ReleaseLineEndRadius = 0.85,
	-- Catch: impact frame (stark black-and-white frame during the freeze), flash, shake, ink lines
	ImpactFrameSeconds = 0.09, -- high-contrast frame (keep <= FreezeFrameSeconds)
	ImpactSaturation = -1,
	ImpactContrast = 1.2,
	ImpactBrightness = 0.15,
	ImpactShakeMagnitude = 1.1, -- studs
	ImpactShakeSeconds = 0.35,
	ImpactPunchDistance = 2.5, -- studs the camera lunges toward the catch
	ImpactPunchSeconds = 0.3,
	FlashColor = Color3.fromRGB(255, 255, 255),
	FlashStartTransparency = 0.1,
	FlashSeconds = 0.22,
	SpeedLineCount = 22,
	SpeedLineSeconds = 0.35,
	SpeedLineThickness = 7, -- px
	SpeedLineLength = 0.24, -- fraction of the screen's short side
	SpeedLineStartRadius = 0.08, -- fraction of the short side, from the catch point
	SpeedLineEndRadius = 0.65,
	SpeedLineColor = Color3.fromRGB(20, 15, 30), -- dark ink lines read against the bright sky
	CatchPopScale = 1.35, -- animal scale punch when grabbed
	CatchPopSeconds = 0.15,
	CarryHangOffset = 0.8, -- gap between boomerang and the top of the carried animal
	CarryMinClearance = 0.3, -- carried animal never dips closer than this to the ground
	CarryDangleDegrees = 14,
	CarryDangleSpeed = 9, -- radians per second
	HandBlendSeconds = 0.08, -- blend from hand to path at release
	ToastSeconds = 1.6,
	BoomerangTiltDegrees = 35, -- bank so the V reads from behind the thrower
	-- Light trail (colour and brightness come from the boomerang's look)
	TrailLifetime = 0.35,
	TrailWidth = 0.9,
	TrailStartTransparency = 0.05,
	TrailLightEmission = 1,
	-- Code-driven throw poses (angles in Config.Pose)
	StanceBlendSeconds = 0.25, -- into / out of the throwing stance
	WindUpSeconds = 0.12, -- snap into the wind-up when you start holding
	WhipSeconds = 0.08, -- wind-up -> release pose (fast!)
	FollowThroughHoldSeconds = 0.14,
	RecoverSeconds = 0.25, -- release pose -> stance
	-- Boomerang held in the hand while in throw mode (hidden while it's out)
	HeldGrip = CFrame.new(0, -0.45, -0.35) * CFrame.Angles(math.rad(90), 0, 0),
	-- Throw mode entry / exit cinematic (GDD §1c)
	EnterSwoopSeconds = 1.0, -- camera swoop to over-the-shoulder
	EnterSwoopArc = 5, -- studs the swoop rises in the middle
	BannerAtSeconds = 0.45, -- "THROW AN ANIMAL!" slams in this long after the swoop starts
	BannerSlamSeconds = 0.16,
	BannerStartScale = 2.8,
	BannerHoldSeconds = 0.7,
	BannerFadeSeconds = 0.25,
	BannerShakeMagnitude = 0.35, -- camera shake when the banner lands
	BannerShakeSeconds = 0.2,
	LeaveSwoopSeconds = 0.4, -- quick reverse swoop back to the normal camera
}

---------------------------------------------------------------------------
-- Throw poses (degrees per R15 joint, as X / Y / Z joint rotations:
-- X = pitch (+ swings a hanging limb forward), Y = twist (+ turns left),
-- Z = roll (+ swings a hanging limb out to the right)). Snappy and exaggerated.
---------------------------------------------------------------------------
local deg = Vector3.new
Config.Pose = {
	Stance = {
		Waist = deg(0, -15, 0),
		RightShoulder = deg(-25, 0, 10),
		LeftShoulder = deg(35, 0, -10),
		RightHip = deg(10, 0, 14),
		LeftHip = deg(-8, 0, -14),
		RightKnee = deg(-18, 0, 0),
		LeftKnee = deg(-10, 0, 0),
	},
	WindUp = {
		Waist = deg(-12, -45, 0), -- lean back, twist the throwing shoulder away
		RightShoulder = deg(-155, 0, 25), -- arm cocked way back over the shoulder
		RightElbow = deg(70, 0, 0),
		LeftShoulder = deg(85, 0, -15), -- off hand points at the target
		RightHip = deg(18, 0, 16),
		LeftHip = deg(-14, 0, -16),
		RightKnee = deg(-30, 0, 0),
		LeftKnee = deg(-12, 0, 0),
	},
	Release = {
		Waist = deg(18, 35, 0), -- whip round and lunge forward
		RightShoulder = deg(105, 0, -10), -- full follow-through
		RightElbow = deg(5, 0, 0),
		LeftShoulder = deg(-40, 0, -20),
		RightHip = deg(-10, 0, 12),
		LeftHip = deg(25, 0, -12),
		RightKnee = deg(-8, 0, 0),
		LeftKnee = deg(-35, 0, 0),
	},
} :: { [string]: { [string]: Vector3 } }

---------------------------------------------------------------------------
-- M2: catch & collect (GDD §5, §8, §9; SCOPE §2–§4)
---------------------------------------------------------------------------
Config.Data = {
	StoreName = "PlayerData_v1", -- ProfileStore store (Studio without API access uses a mock)
	KeyPrefix = "Player_",
}

Config.Economy = {
	IncomeTickSeconds = 1, -- server pays pen income this often
	SellMultiplier = 60, -- an animal sells for this many seconds of its $/s
	OfflineRate = 0.5, -- share of $/s paid while offline
	OfflineCapSeconds = 8 * 3600,
	OfflineMinSeconds = 60, -- shorter absences show no "Welcome back" popup
	BackpackMax = 60, -- caught animals beyond this are sold automatically
	StartingCash = 0,
}

-- Size and mutation rolls. Chance = base chance before luck; Normal takes the rest.
Config.SizeOrder = { "Normal", "Big", "Large", "Huge", "Giant" } :: { Types.SizeName }
Config.Sizes = {
	Normal = { Chance = 0.65, Income = 1, Scale = 1, Word = "", Color = Color3.fromRGB(255, 255, 255) },
	Big = { Chance = 0.2, Income = 1.25, Scale = 1.15, Word = "BIG", Color = Color3.fromRGB(110, 235, 80) },
	Large = { Chance = 0.1, Income = 1.5, Scale = 1.3, Word = "LARGE", Color = Color3.fromRGB(80, 160, 255) },
	Huge = { Chance = 0.045, Income = 3, Scale = 1.7, Word = "HUGE", Color = Color3.fromRGB(185, 90, 255) },
	Giant = { Chance = 0.005, Income = 10, Scale = 2.3, Word = "GIANT", Color = Color3.fromRGB(255, 205, 40) },
} :: { [string]: Types.TierDef }

Config.MutationOrder = { "Normal", "Gold", "Diamond", "Rainbow" } :: { Types.MutationName }
Config.Mutations = {
	Normal = { Chance = 0.939, Income = 1, Scale = 1, Word = "", Color = Color3.fromRGB(255, 255, 255) },
	Gold = { Chance = 0.05, Income = 2, Scale = 1, Word = "GOLD", Color = Color3.fromRGB(255, 200, 40) },
	Diamond = { Chance = 0.01, Income = 4, Scale = 1, Word = "DIAMOND", Color = Color3.fromRGB(110, 235, 255) },
	Rainbow = { Chance = 0.001, Income = 10, Scale = 1, Word = "RAINBOW", Color = Color3.fromRGB(255, 120, 220) },
} :: { [string]: Types.TierDef }

-- Luck = product of the dice; every non-Normal chance is multiplied by Luck^Exponent.
Config.Luck = {
	DiceCount = 5,
	Faces = 6,
	Exponent = 0.3, -- x864 luck -> about x7.6 chance
	MaxBoostedShare = 0.9, -- boosted non-Normal chances are scaled down to at most this total
}

-- Thrower-only catch cinematic (flight + dice, egg, hatch + card)
Config.Reveal = {
	HoldMaxSeconds = 40, -- server releases the boomerang by itself after this
	-- Flight + dice (timings per tier in Config.RevealPacing)
	DimSeconds = 0.25,
	ChaseBack = 7, -- studs behind the boomerang
	ChaseUp = 2.6,
	ChaseLookAhead = 10,
	ChaseFieldOfView = 80,
	ChaseBlendSeconds = 0.35,
	ChaseEdgeInset = 6, -- the chase camera stays this far inside the field's side edges (never in the canyon walls)
	-- Clear view: parts between the camera and the subject fade out locally
	Occlusion = {
		PathMargin = 40, -- studs either side of the throw path to collect parts from
		Radius = 2, -- the view line is this thick
		NearRadius = 4, -- parts this close round the camera fade too
		FadeTo = 0.92, -- LocalTransparencyModifier when blocking
		FadeSpeed = 14, -- per second
		FloorClearance = 0.6, -- parts with tops below ground + this are floors: never faded
	},
	VortexTrails = 6, -- white spiral trails round the path
	VortexRadius = 2.2,
	VortexSpin = 9, -- radians per second
	VortexTransparency = 0.25,
	DiceColor = Color3.fromRGB(255, 190, 40),
	DiceDarkColor = Color3.fromRGB(215, 130, 15),
	PipColor = Color3.fromRGB(90, 45, 10),
	MultiplierFlySeconds = 0.4,
	LuckTextHeight = 52, -- px (scaled with the screen)
	LuckTopScale = 0.1,
	LuckColor = Color3.fromRGB(120, 235, 90),
	TotalSlamSeconds = 0.25,
	TotalShrinkSeconds = 0.3,
	TotalTextHeight = 250, -- the rainbow total slam, mid-screen
	RainbowSpeed = 0.6, -- gradient turns per second
	ZonePillSeconds = 0.9,
	ZonePillSize = Vector2.new(260, 46),
	ZonePillY = 0.3, -- fraction of screen height (centre)
	ZonePillColor = Color3.fromRGB(20, 20, 30),
	ZonePillTransparency = 0.4,
	HideGuis = { "Hud", "Collection", "ThrowMode" }, -- ScreenGuis hidden during the reveal
	-- Egg escalation
	EggHeight = 4.2, -- studs at Normal size
	EggGrowPerStep = 0.18, -- extra scale per size step
	EggFieldOfView = 50,
	FocusFill = 0.42, -- egg / animal height as a fraction of the screen height
	FocusCentre = 0.4, -- look point up the subject (lower = subject sits higher on screen)
	EggGrowFollow = 0.35, -- how much the camera backs off as the egg grows (0 = not at all)
	EggCameraUpRatio = 0.35, -- camera height above the subject centre, x subject height
	CardMinFocus = 3, -- studs: small animals are framed as if at least this tall
	EggPunchStuds = 2.2,
	EggPunchSeconds = 0.25,
	EggRayCount = 10,
	EggVoxelLayers = 13, -- voxel rows in the egg shell
	EggAccent = Color3.fromRGB(255, 215, 60), -- spots on the egg
	ShardShare = 0.35, -- share of egg voxels that fly off on hatch (the rest vanish)
	StepPopSeconds = 0.3, -- [1 in N] / size word pop on each step
	StepPopScale = 1.35,
	EggRaySpin = 0.6, -- radians per second
	EggRayWidth = 0.14, -- ray thickness, fraction of the ray billboard
	EggRayTransparency = 0.15, -- at the ray centre
	OddsTextHeight = 80,
	SizeWordHeight = 70,
	OddsColors = { -- [1 in N] colour per step (cycles if there are more steps)
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(80, 170, 255),
		Color3.fromRGB(185, 90, 255),
		Color3.fromRGB(255, 205, 40),
		Color3.fromRGB(255, 90, 90),
	},
	-- Hatch + card
	HatchSeconds = 0.5,
	ShardCount = 14,
	TypeCharsPerSecond = 16,
	NameTextHeight = 72,
	RarityTextHeight = 40,
	IncomeTextHeight = 48,
	CardSizeWordHeight = 90,
	ConfettiCount = 70,
	ConfettiMin = 12, -- px square size
	ConfettiMax = 22,
	ConfettiColors = {
		Color3.fromRGB(255, 220, 60),
		Color3.fromRGB(255, 160, 40),
		Color3.fromRGB(255, 240, 140),
	},
	ContinueText = "TAP TO CONTINUE",
	ContinueDelay = 0.6, -- before a tap can close the card
	RarityWordColors = {
		Common = Color3.fromRGB(220, 220, 220),
		Uncommon = Color3.fromRGB(110, 235, 80),
	} :: { [string]: Color3 }, -- Rare+ use UIStyle.RarityColors
	IncomeColor = Color3.fromRGB(110, 235, 80),
}

-- Lattice pen tower (behind the throwing platform) + capacity sign
-- Catch reveal pacing (polish step 3). The show follows the *best* of the
-- animal's rarity, its size and its mutation (decision A), so a Common that
-- rolls HUGE gets the Rare-length show with its egg steps. Common/Uncommon
-- cards close by themselves after AutoContinue seconds (decision B); a tap
-- still skips. Dice stay at 5 for every tier (decision C); low tiers roll them
-- together (DiceInterval 0).
Config.RevealPacing = {
	Tiers = {
		-- Flight = slowed outbound flight; EggFirst = first [1 in N] hold; EggStep = each later step.
		Common = {
			Flight = 1.5,
			DiceStart = 0.1,
			DiceInterval = 0,
			DiceTumble = 0.4,
			TotalHold = 0.25,
			EggFirst = 0.5,
			EggStep = 0.5,
			AutoContinue = 1,
		},
		Uncommon = {
			Flight = 2.2,
			DiceStart = 0.15,
			DiceInterval = 0.12,
			DiceTumble = 0.4,
			TotalHold = 0.35,
			EggFirst = 0.8,
			EggStep = 0.8,
			AutoContinue = 1.1,
		},
		Rare = {
			Flight = 3.2,
			DiceStart = 0.25,
			DiceInterval = 0.3,
			DiceTumble = 0.45,
			TotalHold = 0.5,
			EggFirst = 1,
			EggStep = 1.1,
		},
		Epic = {
			Flight = 4,
			DiceStart = 0.35,
			DiceInterval = 0.4,
			DiceTumble = 0.5,
			TotalHold = 0.6,
			EggFirst = 1.2,
			EggStep = 1.4,
		},
		Legendary = {
			Flight = 4.6,
			DiceStart = 0.4,
			DiceInterval = 0.5,
			DiceTumble = 0.55,
			TotalHold = 0.8,
			EggFirst = 1.6,
			EggStep = 1.9,
		},
	} :: { [string]: { [string]: number } },
	SizeTier = { Normal = "Common", Big = "Uncommon", Large = "Rare", Huge = "Rare", Giant = "Epic" } :: { [string]: string },
	MutationTier = { Normal = "Common", Gold = "Rare", Diamond = "Epic", Rainbow = "Legendary" } :: { [string]: string },
}

-- Reveal look (polish step 3): 3D dice in the world, dim shell, vortex beams, studded egg, callouts.
Config.RevealLook = {
	-- Dice are real parts in front of the camera (lit by the world lighting and bloom).
	DieStuds = 0.7, -- die edge in studs
	DieScreenFill = 0.13, -- die edge as a fraction of the screen height once landed
	DieGap = 0.03, -- gap between dice, fraction of the screen height
	DieRowY = 0.66, -- landed row centre, fraction of the screen height from the top
	DieStartDepth = 5, -- dice start this many times further away, then fly in
	DieSpins = 2.2, -- full turns while tumbling in
	DieTilt = 11, -- degrees: landed dice lean a little so their top and side show
	DieThudSeconds = 0.18, -- squash + bounce on landing
	DieThudSquash = 0.22,
	DieReflectance = 0.2,
	DieMaterial = Enum.Material.SmoothPlastic,
	-- The world dims behind a dark shell round the camera; the dice and the
	-- boomerang sit inside it, so they stay bright.
	DimShellRadius = 16,
	DimShellColor = Color3.fromRGB(8, 6, 20),
	DimShellTransparency = 0.45, -- 1 = no dimming
	-- Vortex beams spiralling round the path between the camera and the boomerang.
	VortexBeams = 5,
	VortexBeamLength = 16, -- studs, from the boomerang back toward the camera
	VortexBeamWidth = 0.35,
	VortexBeamCurve = 3.2,
	VortexBeamSpin = 5, -- radians per second
	VortexBeamTransparency = 0.35,
	-- Camera ride
	BankDegrees = 7, -- the chase camera rolls with the vortex
	BankSpeed = 1.6, -- radians per second
	FovKick = 8, -- extra FOV at the start of the flight, easing back
	-- Studded egg
	EggStripeRows = { 3, 4, 8, 9 }, -- shell rows (from the bottom) painted in the second zone colour
	EggSpotThreshold = 0.35, -- noise above this = accent spot
	EggStudded = true,
	-- Callouts: BIG! / HUGE! / GOLD! popping beside the egg on each step
	CalloutHeight = 96, -- px (scaled with the screen)
	CalloutSeconds = 0.9,
	CalloutX = { 0.24, 0.76 }, -- alternating sides, fraction of the screen width
	CalloutY = 0.42,
	CalloutTilt = 12, -- degrees
}

-- The visible return (polish step 4): after the card the camera pulls back over
-- the shoulder and holds a wide view while the boomerang carries the animal
-- home; it lands in the hand with a small flash and the animal pops into the hotbar.
Config.Return = {
	SwoopSeconds = 0.55, -- card -> wide view
	WideBack = 9, -- studs further back than the throw-mode camera
	WideUp = 4, -- and higher
	WideFovAdd = 10, -- degrees wider
	FocusAhead = 28, -- studs: the wide view looks at this point down the throw camera's line
	MaxHoldSeconds = 5, -- give up waiting for the landing after this
	SettleSeconds = 0.45, -- wide view -> normal throw-mode camera after the landing
	LandFlashColor = Color3.fromRGB(255, 245, 200),
	LandFlashSize = 3.2, -- studs, the flash ball's final size
	LandFlashSeconds = 0.3,
	LandLightBrightness = 5,
	LandShakeMagnitude = 0.12,
	LandShakeSeconds = 0.18,
	HotbarPopFrom = 0.2, -- new hotbar slot scale at the start of its bounce
	HotbarPopSeconds = 0.45,
	HotbarFlashColor = Color3.fromRGB(255, 235, 120), -- the new slot's outline flashes this colour
}

-- Plot decoration round the pen (polish step 5). The red brick fence is gone.
Config.PlotDecor = {
	MaxParts = 140, -- per plot; decor stops adding pieces past this
	PathColor = Color3.fromRGB(175, 180, 190), -- stone path from the platform to the tower
	PathColorB = Color3.fromRGB(150, 155, 168),
	PathWidth = 6,
	PathTile = 3, -- studs per stone
	BedColor = Color3.fromRGB(140, 90, 55), -- flower bed soil rim
	BedSize = Vector3.new(8, 0.8, 4),
	FlowerColors = {
		Color3.fromRGB(255, 90, 120),
		Color3.fromRGB(255, 220, 60),
		Color3.fromRGB(180, 110, 255),
		Color3.fromRGB(255, 255, 255),
	},
	BushColor = Color3.fromRGB(70, 190, 70),
	BushColorB = Color3.fromRGB(100, 215, 85),
	TrunkColor = Color3.fromRGB(140, 90, 50),
	LeafColor = Color3.fromRGB(85, 200, 75),
	LeafColorB = Color3.fromRGB(120, 225, 90),
	TreeHeight = 14,
	LampColor = Color3.fromRGB(60, 60, 75),
	LampGlow = Color3.fromRGB(255, 225, 150),
	LampHeight = 7,
}

-- World labels never overlap each other or the HUD (polish step 6). Every
-- billboard/ground label is tagged "WorldLabel" with a kind; each frame the
-- client hides any label whose screen box overlaps the HUD or a label of a
-- higher priority. Kinds in HideInThrowMode are hidden while throwing.
Config.WorldLabels = {
	Tag = "WorldLabel",
	Priorities = { Prompt = 60, Spot = 50, Plot = 40, Income = 30, Rarity = 20, Zone = 10 } :: { [string]: number },
	HideInThrowMode = { Spot = true, Plot = true } :: { [string]: boolean },
	HudGuis = { "Hud", "Collection", "ThrowMode" },
	HudRefreshSeconds = 0.25, -- HUD boxes are re-read this often
	HudMaxFraction = 0.5, -- HUD elements bigger than this share of the screen (containers) are ignored
	Margin = 4, -- px of extra space round each box
}

-- Custom Place / Buy prompts (polish step 6): red action pill, blue key pill
-- (a tap target on touch), the object text above, and a hold bar when needed.
Config.Prompt = {
	Size = Vector2.new(210, 50), -- px (scaled with the screen)
	KeyWidth = 50,
	ObjectTextHeight = 24,
	StudsOffset = Vector3.new(0, 3, 0),
	HoldBarColor = Color3.fromRGB(255, 220, 60),
}

Config.Pen = {
	StartCapacity = 6,
	MaxCapacity = 24,
	SlotPriceBase = 500, -- next cube costs SlotPriceBase * SlotPriceGrowth^(cubes bought)
	SlotPriceGrowth = 1.6,
	CubeSize = 9, -- studs, one open cube per animal
	Columns = 3, -- cubes per row; the tower grows upward
	Depth = 2, -- rows front-to-back (Columns x Depth cubes per level)
	TowerBack = 5, -- studs: the tower sits this far behind the pen floor's centre (decor goes in front)
	BeamThickness = 1, -- chunky studded beams
	BeamColor = Color3.fromRGB(255, 226, 150), -- beams and lattice (light tone)
	BeamAccent = Color3.fromRGB(255, 150, 45), -- posts (dark tone)
	LatticeThickness = 0.5,
	FloorColor = Color3.fromRGB(120, 215, 255),
	AnimalFit = 0.85, -- an animal (at its size scale) fills at most this much of a cube
	LabelHeight = 40, -- px of the floating $/s label
	LabelColor = Color3.fromRGB(110, 235, 80),
	PlacePromptDistance = 14,
	SignSize = Vector3.new(11, 7, 1),
	SignColor = Color3.fromRGB(150, 95, 50),
	SignBoardColor = Color3.fromRGB(230, 170, 60),
	PenFullText = "Pen full!",
}

-- Bottom-centre hotbar: slot 1 = boomerang, then carried animals
Config.Hotbar = {
	AnimalSlots = 3,
	SlotSize = 64, -- px (scaled with the screen)
	SlotGap = 8,
	BottomMargin = 10,
	SlotColor = Color3.fromRGB(30, 30, 40),
	SelectedColor = Color3.fromRGB(110, 235, 80),
	Keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four },
	CarryOffset = CFrame.new(0, 0.6, -1.6), -- carried animal, relative to the character root (front, chest high)
}

-- "My Animals" panel (right side)
Config.AnimalsPanel = {
	WidthScale = 0.36, -- of the screen width
	MinWidth = 300,
	MaxWidth = 430,
	PhoneWidthScale = 0.48, -- touch devices
	HeaderColor = Color3.fromRGB(255, 205, 40),
	HeaderColor2 = Color3.fromRGB(245, 160, 20),
	BodyColor = Color3.fromRGB(28, 26, 38),
	CardColor = Color3.fromRGB(18, 16, 26),
	CardHeight = 104,
	TabColor = Color3.fromRGB(60, 140, 255),
	CloseColor = Color3.fromRGB(230, 50, 50),
	SlideSeconds = 0.25,
}

-- Floating banners ("Pen full!", "Welcome back!")
Config.Notice = {
	Seconds = 1.6,
	Size = Vector2.new(380, 56),
	Color = Color3.fromRGB(215, 35, 45),
	WelcomeColor = Color3.fromRGB(45, 170, 60),
}

---------------------------------------------------------------------------
-- Debug
---------------------------------------------------------------------------
Config.Debug = {
	LogThrows = true, -- print own throw results on the client (turn off before launch)
}

return Config
