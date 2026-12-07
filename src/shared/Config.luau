--!strict
-- Every tunable number in the game lives here. Services and controllers read
-- from this module; they must not hard-code gameplay values.

local Types = require(script.Parent.Types)

type ZoneDef = Types.ZoneDef
type RarityDef = Types.RarityDef
type AnimalDef = Types.AnimalDef

local Config = {}

---------------------------------------------------------------------------
-- World layout (studs). Each plot's lane runs along +Z from the front edge
-- of its throwing platform ("lane origin").
---------------------------------------------------------------------------
Config.World = {
	PlotCount = 6,
	PlotSpacing = 64, -- X distance between neighbouring lane centres
	OriginZ = -180, -- world Z of every lane origin
	GroundY = 0,
	GroundThickness = 2,
	LaneWidth = 40,
	LaneStartGap = 8, -- gap between platform front edge and the start of zone 1
	ZoneLength = 120,
	ZoneCount = 3, -- zones built in the MVP lane
	ActiveZoneCount = 1, -- Milestone 1: only the Meadow spawns animals and can be aimed at
	LaneEdgeHeight = 2, -- chunky brick rails along lane sides
	LaneEdgeWidth = 2,
	PlatformSize = Vector3.new(24, 2, 14),
	PenSize = Vector3.new(36, 1, 26),
	PenGap = 4, -- between back of platform and front of pen
	ZoneSignHeight = 10,
}

-- Look of the code-built voxel / brick world (sizes in studs).
-- SurfaceType.Studs doesn't render on these parts, so studs are a tiled
-- Texture (assets/stud.png, uploaded) on every block's top face.
Config.WorldStyle = {
	BlockMaterial = Enum.Material.SmoothPlastic,
	StudTexture = "rbxassetid://137443881193431",
	StudSize = 2, -- studs per stud-bump tile edge (bigger = chunkier toy look)
	StudTransparency = 0, -- texture alpha already holds the shading
	TileSize = 8, -- lane checkerboard tile edge (must divide LaneWidth and ZoneLength)
	GroundTileSize = 16, -- checkerboard outside the lanes
	GroundTileA = Color3.fromRGB(70, 175, 70),
	GroundTileB = Color3.fromRGB(88, 192, 84),
	GroundMargin = 40, -- ground extends this far past the outermost plots and lane ends
	GroundDrop = 0.05, -- ground top sits this far below lane strips (avoids z-fighting)
	GroundTileRaise = 0.02, -- B tiles sit this far above the ground slab
	StripThickness = 1,
	PlatformColor = Color3.fromRGB(255, 150, 35),
	PenFloorColor = Color3.fromRGB(255, 215, 110),
	PenFenceColor = Color3.fromRGB(235, 60, 60),
	PenFenceHeight = 2.5,
	PenFenceThickness = 1,
	SignSize = Vector3.new(12, 4, 1),
	SignStrokeThickness = 4, -- px outline on sign text
	OwnerSignHeight = 12, -- above the pen floor
	OwnerSignSize = UDim2.fromOffset(220, 50),
	SpawnHeightAbovePlatform = 3,
	-- Post-processing: push colours toward the saturated toy look
	Saturation = 0.2,
	Contrast = 0.05,
}

local function zonePalette(
	tileA: Color3,
	tileB: Color3,
	rail: Color3,
	sign: Color3,
	signText: Color3
): Types.ZonePalette
	return { TileA = tileA, TileB = tileB, Rail = rail, Sign = sign, SignText = signText }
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
			Color3.fromRGB(255, 165, 30),
			Color3.fromRGB(255, 255, 255)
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
			Color3.fromRGB(125, 70, 35),
			Color3.fromRGB(255, 240, 200)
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
			Color3.fromRGB(215, 85, 35),
			Color3.fromRGB(255, 255, 255)
		),
	},
} :: { ZoneDef }

---------------------------------------------------------------------------
-- Rarity
---------------------------------------------------------------------------
Config.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { Types.Rarity }

Config.Rarities = {
	Common = { SpawnWeight = 60, Speed = 6, GlowColor = nil, Particles = false },
	Uncommon = { SpawnWeight = 25, Speed = 8, GlowColor = Color3.fromRGB(80, 220, 90), Particles = false },
	Rare = { SpawnWeight = 10, Speed = 10, GlowColor = Color3.fromRGB(70, 140, 255), Particles = false },
	Epic = { SpawnWeight = 4, Speed = 12, GlowColor = Color3.fromRGB(170, 80, 255), Particles = false },
	Legendary = { SpawnWeight = 1, Speed = 14, GlowColor = Color3.fromRGB(255, 200, 40), Particles = true },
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

-- Camera snap after each spawn (client), so the view starts looking down the lane.
Config.Camera = {
	SpawnBackDistance = 14,
	SpawnHeight = 7,
	SpawnLookAhead = 20,
	SpawnSettleTimeout = 2, -- seconds to wait for the server to place the character
	SpawnSettleDistance = 4, -- "placed" = within this many studs of the plot's spawn point
}

---------------------------------------------------------------------------
-- Animal spawning and wandering (per lane)
---------------------------------------------------------------------------
Config.Spawning = {
	IntervalSeconds = 1.6, -- per active zone, per lane
	MaxAnimalsPerZone = 12,
	ZoneInset = 2, -- spawn/despawn this far inside the zone ends
	EdgeMargin = 3, -- keep wander path this far inside the lane edges
	WanderAmplitudeMin = 2,
	WanderAmplitudeMax = 6,
	WanderFrequencyMin = 0.06, -- Hz
	WanderFrequencyMax = 0.18,
	WanderSecondaryRatio = 0.35, -- second sine: amplitude ratio to the first
	WanderSecondaryFrequencyScale = 2.7, -- second sine: frequency ratio to the first
	PrewarmOnAssign = true, -- fill a new owner's lane immediately (backdated spawn times)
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
	TagMinRarity = "Rare", -- floating RARE / EPIC / LEGENDARY tag + name from here up
	TagSize = UDim2.fromOffset(150, 64),
	TagHeight = 2, -- studs above the body top
	TagMaxDistance = 160,
	TagChipFraction = 0.55, -- share of the tag height used by the rarity chip
	TagStrokeThickness = 3,
	HopHeight = 0.35,
	HopsPerStud = 0.35, -- hop rate scales with walking speed
	LegendarySparkleRate = 12,
}

---------------------------------------------------------------------------
-- Throwing (server-validated timeline; shared by server and clients)
---------------------------------------------------------------------------
Config.Throw = {
	CooldownSeconds = 1.2, -- Stick boomerang; per-boomerang values arrive with the shop (M2)
	CooldownToleranceSeconds = 0.05, -- jitter allowance between consecutive throw times
	MaxRewindSeconds = 0.25, -- lag compensation: oldest throw time the server accepts
	LaunchHeight = 5, -- boomerang flight height above lane ground (about hand height on the platform)
	OutboundTimeMin = 0.45, -- flight time to a target at Aim.MinDistance
	OutboundTimeMax = 1.2, -- flight time to a target at Aim.MaxDistance
	OutboundEasePower = 1.6, -- >1 = fast release, slowing as it reaches the target
	ReturnTimeMultiplier = 1.0, -- empty return vs. outbound time for the same distance
	CarryReturnTimeMultiplier = 1.15, -- carrying an animal comes back a little heavier
	CurveWidthRatio = 0.22, -- sideways bulge as a fraction of flight distance
	CurveWidthMin = 3,
	CurveWidthMax = 16,
	ArcHeight = 2.5, -- extra height at the middle of each leg
	MaxInFlightPerPlayer = 3,
}

---------------------------------------------------------------------------
-- Aim + timing meter (client input; distances/hit radius also validated on the server)
---------------------------------------------------------------------------
local AIM_FAR_MARGIN = 2 -- farthest target stays this far inside the last active zone's end

Config.Aim = {
	MinDistance = 12, -- target distance from the launch point at meter 0
	-- Meter max = your reach. M1: the end of the active zones (the Meadow).
	-- M2 replaces this with a per-player reach from Range.
	MaxDistance = Config.World.LaneStartGap + Config.World.ZoneLength * Config.World.ActiveZoneCount - AIM_FAR_MARGIN,
	SweepSeconds = 1.2, -- one sweep, 0 -> max; the meter ping-pongs max -> 0 -> max ...
	SweepShape = "Linear", -- "Linear" (constant speed) or "Sine" (lingers at the ends)
	MaxAngleDegrees = 75, -- aim direction limit either side of straight down the lane
	EdgeMargin = 2, -- target stays this far inside the lane edges
	ValidationTolerance = 0.5, -- server slack on distance/lane checks (float noise)
	HitRadius = 5, -- an animal whose centre is this close to the target when the boomerang arrives is caught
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
-- UI look (fat outlined cartoon style)
---------------------------------------------------------------------------
Config.UI = {
	HeadingFont = Enum.Font.LuckiestGuy, -- headings and big numbers
	BodyFont = Enum.Font.FredokaOne, -- small text
	TextColor = Color3.fromRGB(255, 255, 255),
	OutlineColor = Color3.fromRGB(25, 20, 40),
	TextStrokeThickness = 3,
}

-- Timing meter: big vertical bar on the left of the screen.
Config.Meter = {
	Width = 70, -- px
	-- Sits in the upper-left so it stays clear of the mobile thumbstick (bottom-left).
	TopScale = 0.1, -- label top, as a fraction of screen height
	HeightScale = 0.46, -- bar height as a fraction of screen height
	MinHeight = 140, -- px clamp so it stays readable on small phones
	MaxHeight = 400,
	LeftOffset = 28, -- px from the left edge
	CornerRadius = 18,
	OutlineThickness = 6,
	Padding = 7, -- px inside the outline around the fill
	BackColor = Color3.fromRGB(45, 40, 75),
	FillBottomColor = Color3.fromRGB(90, 230, 80),
	FillMidColor = Color3.fromRGB(255, 220, 50),
	FillTopColor = Color3.fromRGB(255, 80, 60),
	CooldownColor = Color3.fromRGB(130, 130, 150),
	MarkerHeight = 12, -- px; white bar riding the top of the fill
	MarkerOverhang = 10, -- px the marker sticks out each side of the bar
	MarkerColor = Color3.fromRGB(255, 255, 255),
	LabelText = "POWER",
	LabelHeight = 34, -- px, above the bar
}

---------------------------------------------------------------------------
-- Feel (client presentation; freeze-frame is also part of the shared timeline)
---------------------------------------------------------------------------
Config.Feel = {
	SpinRevolutionsPerSecond = 7,
	FreezeFrameSeconds = 0.1, -- boomerang holds at the catch point (shared timeline)
	CameraKickMagnitude = 0.5, -- studs of camera shake on catch
	CameraKickDuration = 0.18,
	-- Camera follows your boomerang outward on release, then eases back
	CameraFollowWeight = 0.5, -- 0 = keep looking ahead, 1 = look straight at the boomerang
	CameraFollowPush = 6, -- studs the camera slides toward the boomerang at full weight
	CameraFollowInSeconds = 0.25,
	CameraFollowOutSeconds = 0.45, -- after the boomerang turns around
	-- Catch flash + speed lines (screen UI, local thrower only)
	FlashColor = Color3.fromRGB(255, 255, 255),
	FlashStartTransparency = 0.35,
	FlashSeconds = 0.2,
	SpeedLineCount = 20,
	SpeedLineSeconds = 0.35,
	SpeedLineThickness = 7, -- px
	SpeedLineLength = 0.22, -- fraction of the screen's short side
	SpeedLineStartRadius = 0.08, -- fraction of the short side, from the catch point
	SpeedLineEndRadius = 0.6,
	SpeedLineColor = Color3.fromRGB(255, 255, 255),
	CatchPopScale = 1.35, -- animal scale punch when grabbed
	CatchPopSeconds = 0.15,
	CarryHangOffset = 0.8, -- gap between boomerang and the top of the carried animal
	CarryMinClearance = 0.3, -- carried animal never dips closer than this to the ground
	CarryDangleDegrees = 14,
	CarryDangleSpeed = 9, -- radians per second
	HandBlendSeconds = 0.08, -- blend from hand to path at release
	ToastSeconds = 1.6,
	-- Boomerang model: VoxelArt.Boomerang built at this many studs per grid unit
	BoomerangVoxelUnit = 1.5,
	BoomerangTiltDegrees = 35, -- bank so the V reads from behind the thrower
	-- Trail
	TrailLifetime = 0.3,
	TrailWidth = 2.2,
	TrailColor = Color3.fromRGB(255, 240, 200),
	TrailStartTransparency = 0.3,
	-- Throw swing (code-driven, right shoulder; one-shot on release)
	SwingBackDegrees = 60, -- quick pull back
	SwingBackSeconds = 0.07,
	SwingForwardDegrees = 110, -- peak of the follow-through
	SwingForwardSeconds = 0.14,
	SwingRecoverSeconds = 0.3,
}

---------------------------------------------------------------------------
-- Debug
---------------------------------------------------------------------------
Config.Debug = {
	LogThrows = true, -- print own throw results on the client (turn off before launch)
}

return Config
