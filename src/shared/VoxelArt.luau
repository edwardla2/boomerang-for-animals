--!strict
-- Voxel art data: each model is a small list of blocks in grid units plus a
-- palette. VoxelBuilder turns a layout into parts; AnimalCatalog derives an
-- animal's Size from its layout's bounds, so server and clients agree.
-- Grid axes: +X right, +Y up, -Z forward (the face/head points to -Z).
-- Block = min corner (x, y, z), size (w, h, d), palette key.

export type Block = { Min: Vector3, Size: Vector3, Color: string }
export type Layout = {
	Colors: { [string]: Color3 },
	Blocks: { Block },
	Scale: number?, -- extra multiplier on the grid unit (default 1)
}

local VoxelArt = {}

local function b(x: number, y: number, z: number, w: number, h: number, d: number, color: string): Block
	return { Min = Vector3.new(x, y, z), Size = Vector3.new(w, h, d), Color = color }
end

local rgb = Color3.fromRGB
local EYE = rgb(25, 25, 35)

-- Mirror a block across the layout's X centre line (for symmetric pairs).
local function pair(blocks: { Block }, width: number, block: Block)
	table.insert(blocks, block)
	local mirrored = width - block.Min.X - block.Size.X
	table.insert(blocks, b(mirrored, block.Min.Y, block.Min.Z, block.Size.X, block.Size.Y, block.Size.Z, block.Color))
end

local function layout(
	colors: { [string]: Color3 },
	width: number,
	build: (add: (Block) -> (), mirror: (Block) -> ()) -> ()
): Layout
	local blocks: { Block } = {}
	build(function(block)
		table.insert(blocks, block)
	end, function(block)
		pair(blocks, width, block)
	end)
	return { Colors = colors, Blocks = blocks }
end

VoxelArt.Animals = {} :: { [string]: Layout }

-- Shared face colours: every animal gets the same big cute eyes and blush.
local function withFace(colors: { [string]: Color3 }): { [string]: Color3 }
	colors.eyeWhite = colors.eyeWhite or rgb(255, 255, 255)
	colors.eye = colors.eye or EYE
	colors.blush = colors.blush or rgb(255, 150, 170)
	return colors
end

-- Big cute eyes on a front face at z = zf (the Owl's proportions): a white
-- square of side s, a tall pupil toward the centre and a small shine.
-- x is the left eye's outer edge; the right eye is mirrored.
local function eyes(mirror: (Block) -> (), x: number, y: number, zf: number, s: number)
	mirror(b(x, y, zf - 0.15, s, s, 0.15, "eyeWhite"))
	mirror(b(x + s * 0.37, y + s * 0.07, zf - 0.25, s * 0.53, s * 0.63, 0.1, "eye"))
	mirror(b(x + s * 0.63, y + s * 0.47, zf - 0.3, s * 0.17, s * 0.17, 0.05, "eyeWhite"))
end

-- Blush patch under the left eye (mirrored).
local function blush(mirror: (Block) -> (), x: number, y: number, zf: number)
	mirror(b(x, y, zf - 0.05, 0.5, 0.25, 0.05, "blush"))
end

-- Meadow animals follow the Fox/Owl bar: a few chunky blocks, flat bright
-- colours, a big head with big white-and-black eyes, blush, clear silhouette.

-- Bunny: soft grey with a white muzzle, belly and paws, tall pink-lined ears.
VoxelArt.Animals.Bunny = layout(
	withFace({
		fur = rgb(200, 184, 176),
		white = rgb(255, 255, 255),
		pink = rgb(255, 140, 175),
	}),
	4,
	function(add, mirror)
		mirror(b(0.1, 0, 1.8, 1.4, 0.8, 2.2, "white")) -- back paws
		mirror(b(0.7, 0, -0.5, 0.9, 0.7, 1, "white")) -- front paws
		add(b(0.2, 0.6, 0.2, 3.6, 2.8, 3.8, "fur")) -- body
		add(b(0.9, 0.7, 0.1, 2.2, 1.9, 0.1, "white")) -- belly
		add(b(0, 2.6, -1.4, 4, 3.2, 3, "fur")) -- head
		add(b(1.25, 2.7, -1.6, 1.5, 0.9, 0.2, "white")) -- muzzle
		add(b(1.7, 3.3, -1.75, 0.6, 0.4, 0.15, "pink")) -- nose
		eyes(mirror, 0.45, 3.9, -1.4, 1.2)
		blush(mirror, 0.25, 3.55, -1.4)
		mirror(b(0.5, 5.8, -0.4, 1, 3, 0.8, "fur")) -- ears
		mirror(b(0.7, 6.1, -0.45, 0.6, 2.4, 0.05, "pink")) -- inner ears
		add(b(1.4, 1.4, 4, 1.2, 1.2, 0.8, "white")) -- tail
	end
)

-- Chicken: round white body, big head, orange beak and feet, red comb.
VoxelArt.Animals.Chicken = layout(
	withFace({
		white = rgb(255, 255, 250),
		wing = rgb(242, 232, 214),
		red = rgb(240, 45, 45),
		beak = rgb(255, 170, 30),
	}),
	4,
	function(add, mirror)
		mirror(b(1, 0, 1.2, 0.5, 1.2, 0.5, "beak")) -- legs
		mirror(b(0.8, 0, 0.7, 0.9, 0.3, 0.9, "beak")) -- toes
		add(b(0, 1.2, 0, 4, 2.8, 4, "white")) -- body
		mirror(b(-0.4, 1.7, 0.8, 0.4, 1.8, 2.4, "wing"))
		add(b(1, 3.4, 3.6, 2, 1.8, 1, "white")) -- tail
		add(b(0.3, 3.6, -0.8, 3.4, 3, 3, "white")) -- head
		add(b(1.4, 6.6, -0.4, 1.2, 0.9, 1.8, "red")) -- comb
		add(b(1.6, 7.5, 0.1, 0.8, 0.5, 0.8, "red")) -- comb top
		eyes(mirror, 0.55, 4.9, -0.8, 1.1)
		blush(mirror, 0.4, 4.5, -0.8)
		add(b(1.5, 4.3, -1.5, 1, 0.7, 0.7, "beak"))
		add(b(1.7, 3.7, -1.1, 0.6, 0.7, 0.35, "red")) -- wattle
	end
)

-- Sheep: fluffy white wool, a cream face under a wool fringe, grey legs.
VoxelArt.Animals.Sheep = layout(
	withFace({
		wool = rgb(255, 255, 255),
		wool2 = rgb(238, 238, 245),
		face = rgb(250, 190, 155),
		leg = rgb(125, 100, 90),
		nose = rgb(255, 130, 150),
	}),
	5,
	function(add, mirror)
		mirror(b(0.6, 0, 0.8, 1, 1.4, 1, "leg")) -- front legs
		mirror(b(0.6, 0, 4.2, 1, 1.4, 1, "leg")) -- back legs
		add(b(0, 1.4, 0, 5, 3.4, 6, "wool")) -- body
		add(b(0.5, 4.8, 0.5, 4, 0.6, 5, "wool2")) -- fluffy top
		add(b(2, 3.6, 6, 1, 1, 0.6, "wool")) -- tail
		add(b(0.6, 2.6, -2.4, 3.8, 3.2, 2.8, "face")) -- head
		add(b(0.4, 5.4, -2.6, 4.2, 1.1, 2.6, "wool")) -- wool fringe
		mirror(b(-0.3, 4.4, -1.6, 1, 0.6, 1, "face")) -- ears
		eyes(mirror, 1, 3.8, -2.4, 1.2)
		blush(mirror, 0.75, 3.45, -2.4)
		add(b(2.2, 3, -2.5, 0.6, 0.35, 0.1, "nose"))
	end
)

-- Pig: bright pink, a head as wide as the body, big snout and ears.
VoxelArt.Animals.Pig = layout(
	withFace({
		pink = rgb(255, 170, 190),
		snout = rgb(255, 120, 150),
		dark = rgb(150, 55, 80),
		blush = rgb(255, 110, 140),
	}),
	4,
	function(add, mirror)
		mirror(b(0.4, 0, 0.6, 1, 1, 1, "snout")) -- front legs
		mirror(b(0.4, 0, 3.8, 1, 1, 1, "snout")) -- back legs
		add(b(0, 1, 0, 4, 2.8, 5.2, "pink")) -- body
		add(b(-0.2, 1.6, -2.6, 4.4, 3.2, 2.8, "pink")) -- head
		add(b(1.1, 2, -3.2, 1.8, 1.2, 0.6, "snout"))
		mirror(b(1.4, 2.35, -3.25, 0.35, 0.5, 0.05, "dark")) -- nostrils
		eyes(mirror, 0.45, 3.25, -2.6, 1.1)
		blush(mirror, 0.05, 2.75, -2.6)
		mirror(b(0.1, 4.8, -1.9, 1.1, 0.8, 1, "snout")) -- ears
		add(b(1.7, 3, 5.2, 0.6, 0.6, 0.6, "snout")) -- tail
	end
)

-- Fox: the bar. Orange with a white chest, snout and tail tip, dark legs.
VoxelArt.Animals.Fox = layout(
	withFace({
		orange = rgb(255, 120, 30),
		white = rgb(255, 250, 240),
		dark = rgb(50, 35, 35),
	}),
	3,
	function(add, mirror)
		mirror(b(0.3, 0, 0.8, 0.8, 1.5, 0.8, "dark")) -- front legs
		mirror(b(0.3, 0, 4.2, 0.8, 1.5, 0.8, "dark")) -- back legs
		add(b(0, 1.5, 0, 3, 2.2, 5.5, "orange")) -- body
		add(b(0.5, 1.4, -0.1, 2, 1.4, 1, "white")) -- chest
		add(b(0, 2.4, -2.4, 3, 2.6, 2.6, "orange")) -- head
		mirror(b(0, 2.4, -2.45, 0.8, 0.8, 0.05, "white")) -- cheeks
		add(b(0.9, 2.4, -3.2, 1.2, 0.9, 0.8, "white")) -- snout
		add(b(1.25, 3, -3.3, 0.5, 0.4, 0.15, "dark")) -- nose
		eyes(mirror, 0.2, 3.6, -2.4, 0.9)
		mirror(b(0.2, 5, -1.4, 0.9, 1.3, 0.6, "orange")) -- ears
		mirror(b(0.4, 5.15, -1.45, 0.5, 0.9, 0.05, "white")) -- inner ears
		add(b(0.9, 2.3, 5.5, 1.2, 1.2, 2.5, "orange")) -- tail
		add(b(0.9, 2.3, 8, 1.2, 1.2, 1, "white")) -- tail tip
	end
)

-- Owl: chibi proportions (head wider than body), pale tan (kept clear of Gold mutation and the Golden Deer) with a white
-- belly, a cream face plate and big white-and-black eyes.
VoxelArt.Animals.Owl = layout(
	{
		tan = rgb(238, 186, 132),
		wing = rgb(220, 125, 50),
		belly = rgb(255, 252, 245),
		face = rgb(255, 236, 200),
		eyeWhite = rgb(255, 255, 255),
		beak = rgb(255, 140, 30),
		blush = rgb(255, 150, 170),
		eye = EYE,
	},
	4,
	function(add, mirror)
		mirror(b(0.7, 0, -0.3, 0.9, 0.4, 1, "beak")) -- feet
		add(b(0.5, 0.4, 0.3, 3, 0.4, 2.8, "tan")) -- body: narrower bottom step
		add(b(0.1, 0.8, 0, 3.8, 2.6, 3.4, "tan")) -- body
		add(b(0.7, 0.6, -0.1, 2.6, 2.4, 0.1, "belly"))
		mirror(b(-0.3, 1, 0.4, 0.4, 2.3, 2.6, "wing"))
		add(b(1.2, 0.6, 3.4, 1.6, 1, 0.8, "wing")) -- tail
		add(b(-0.2, 3.4, -0.2, 4.4, 2.4, 3.8, "tan")) -- head
		add(b(0.3, 5.8, 0, 3.4, 0.4, 3.4, "tan")) -- rounded crown step
		add(b(0.1, 3.6, -0.3, 3.8, 2.3, 0.1, "face"))
		mirror(b(0.3, 4.1, -0.45, 1.5, 1.5, 0.15, "eyeWhite")) -- eyes
		mirror(b(0.85, 4.2, -0.55, 0.8, 0.95, 0.1, "eye")) -- pupils
		mirror(b(1.25, 4.8, -0.6, 0.25, 0.25, 0.05, "eyeWhite")) -- shine
		mirror(b(0.3, 3.75, -0.35, 0.55, 0.25, 0.05, "blush"))
		add(b(1.65, 3.75, -0.6, 0.7, 0.6, 0.4, "beak"))
		add(b(1.8, 3.5, -0.55, 0.4, 0.3, 0.3, "beak")) -- beak tip
		mirror(b(0, 5.8, 0.6, 1, 1.1, 1.2, "wing")) -- ear tufts
		mirror(b(-0.25, 6.7, 0.8, 0.6, 0.5, 0.8, "wing"))
	end
)

-- Golden Deer: saturated gold with cream spots, snout and antlers.
VoxelArt.Animals.GoldenDeer = layout(
	withFace({
		gold = rgb(255, 200, 40),
		darkGold = rgb(215, 150, 20),
		cream = rgb(255, 240, 190),
		antler = rgb(255, 250, 220),
		dark = rgb(90, 55, 20),
	}),
	3.5,
	function(add, mirror)
		mirror(b(0.3, 0, 0.5, 0.8, 2.5, 0.8, "darkGold")) -- front legs
		mirror(b(0.3, 0, 5.2, 0.8, 2.5, 0.8, "darkGold")) -- back legs
		add(b(0, 2.5, 0, 3.5, 2.2, 6.5, "gold")) -- body
		add(b(0.5, 2.3, 1, 2.5, 0.4, 4.5, "cream")) -- belly
		mirror(b(0.5, 4.7, 2, 0.6, 0.1, 0.6, "cream")) -- back spots
		mirror(b(0.9, 4.7, 4, 0.5, 0.1, 0.5, "cream"))
		add(b(1, 4, -0.5, 1.5, 2, 1.5, "gold")) -- neck
		add(b(0.35, 5.4, -2.2, 2.8, 2.4, 2.8, "gold")) -- head
		add(b(1.05, 5.4, -2.9, 1.4, 1, 0.8, "cream")) -- snout
		add(b(1.5, 6.05, -3, 0.5, 0.35, 0.15, "dark")) -- nose
		eyes(mirror, 0.45, 6.5, -2.2, 0.95)
		blush(mirror, 0.4, 6.15, -2.2)
		mirror(b(-0.3, 7, -1.2, 0.8, 0.5, 0.6, "gold")) -- ears
		mirror(b(0.7, 7.8, -1, 0.4, 1.6, 0.4, "antler"))
		mirror(b(0.1, 8.8, -1, 0.6, 0.4, 0.4, "antler"))
		mirror(b(0.1, 9.2, -1, 0.4, 0.9, 0.4, "antler"))
		add(b(1.4, 4.2, 6.5, 0.7, 0.7, 0.5, "cream")) -- tail
	end
)

-- Axis-aligned bounds of a layout in grid units.
function VoxelArt.bounds(l: Layout): (Vector3, Vector3)
	local lo = Vector3.one * math.huge
	local hi = -lo
	for _, block in l.Blocks do
		lo = lo:Min(block.Min)
		hi = hi:Max(block.Min + block.Size)
	end
	return lo, hi
end

-- Per-animal size tweaks (multiplier on AnimalStyle.VoxelUnit).
VoxelArt.Animals.Fox.Scale = 1.15
VoxelArt.Animals.Owl.Scale = 1.1
VoxelArt.Animals.GoldenDeer.Scale = 1.3

return VoxelArt
