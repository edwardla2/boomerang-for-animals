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
	FieldEdgeHeight = 3, -- brick walls along the field sides (dividers between plots)
	FieldEdgeWidth = 2,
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
	PenFenceColor = Color3.fromRGB(235, 60, 60),
	PenFenceHeight = 2.5,
	PenFenceThickness = 1,
	SignSize = Vector3.new(12, 4, 1), -- invisible anchor; the outlined text fills its front face
	SignPixelsPerStud = 25, -- SurfaceGui resolution of the sign text (sets its outline weight)
	OwnerSignHeight = 12, -- above the pen floor
	OwnerSignSize = UDim2.fromOffset(220, 50),
	SpawnHeightAbovePlatform = 3,
	-- Post-processing: push colours toward the saturated toy look
	Saturation = 0.2,
	Contrast = 0.05,
}

-- SignText = zone colour of the band sign's outlined text (no board behind it).
local function zonePalette(tileA: Color3, tileB: Color3, rail: Color3, signText: Color3): Types.ZonePalette
	return { TileA = tileA, TileB = tileB, Rail = rail, SignText = signText }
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
			Color3.fromRGB(150, 250, 90)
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
			Color3.fromRGB(60, 205, 110)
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
			Color3.fromRGB(255, 190, 45)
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
	TagMinRarity = "Rare", -- floating RARE / EPIC / LEGENDARY tag + name from here up
	TagSize = UDim2.fromOffset(150, 64),
	TagHeight = 2, -- studs above the body top
	TagMaxDistance = 160,
	TagRarityFraction = 0.55, -- share of the tag height used by the rarity word (rest: the name)
	-- Declutter: overlapping tags stack upward on screen; far tags fade until aimed at.
	TagStackGap = 4, -- px between stacked tags
	TagOverlapWidth = 0.8, -- fraction of TagSize.X that counts as overlapping sideways
	TagStackMaxSteps = 8, -- most times one tag is pushed up per frame
	TagStackSmoothing = 14, -- per second; how fast a tag slides to its stacked spot
	TagNearDistance = 26, -- tags within this flat distance of your launch point stay fully visible
	TagFocusRadius = 16, -- ... as do tags within this distance of your target circle while aiming
	TagFadedTransparency = 0.8, -- transparency of tags outside both areas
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
	CarryReturnTimeMultiplier = 1.15, -- carrying an animal comes back a little heavier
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
	-- Over-the-shoulder camera, in the spot's frame (studs)
	ShoulderRight = 2.4, -- camera sits right of the character ...
	ShoulderUp = 8, -- ... this high above the pad ...
	ShoulderBack = 8, -- ... and this far behind the spot
	LookAhead = 26, -- looks at the field this far in front of the spot, at ground level
	ShoulderFieldOfView = 70,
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
	BannerRotation = -4, -- degrees
	BannerTopScale = 0.17, -- banner centre, fraction of screen height (top-centre)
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

-- Timing meter: big vertical bar on the left of the screen (look in UIStyle.Bar).
Config.Meter = {
	Width = 70, -- px
	-- Sits in the upper-left so it stays clear of the mobile thumbstick (bottom-left).
	TopScale = 0.12, -- bar top, as a fraction of screen height
	HeightScale = 0.46, -- bar height as a fraction of screen height
	MinHeight = 140, -- px clamp so it stays readable on small phones
	MaxHeight = 400,
	LeftOffset = 28, -- px from the left edge
	MarkerHeight = 10, -- px; white bar riding the top of the fill
	MarkerOverhang = 10, -- px the marker sticks out each side of the bar
	MarkerColor = Color3.fromRGB(255, 255, 255),
	LabelText = "POWER", -- white outlined text inside the track, reading bottom-to-top
	LabelThickness = 0.6, -- text height as a fraction of the bar width
	LabelLength = 0.8, -- text length as a fraction of the bar height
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
-- Debug
---------------------------------------------------------------------------
Config.Debug = {
	LogThrows = true, -- print own throw results on the client (turn off before launch)
}

return Config
