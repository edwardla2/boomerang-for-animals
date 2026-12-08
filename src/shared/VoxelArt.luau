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

local VoxelSculpt = require(script.Parent.VoxelSculpt)

local VoxelArt = {}

local function b(x: number, y: number, z: number, w: number, h: number, d: number, color: string): Block
	return { Min = Vector3.new(x, y, z), Size = Vector3.new(w, h, d), Color = color }
end

local rgb = Color3.fromRGB
-- Sculpted animals: grid units per sculpt cell, and the field version's
-- downsample (k cells -> 1, min fill, palette keys that always survive).
local OWL_VOXEL = 0.22
local FIELD_LOD = 2
local FIELD_LOD_FILL = 0.375
local FIELD_LOD_KEEP = { "eye", "beak" }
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
-- Lower-detail versions for the field, where many animals show at once.
-- Animals without one use their full layout there too.
VoxelArt.Field = {} :: { [string]: Layout }

VoxelArt.Animals.Bunny = layout(
	{
		fur = rgb(225, 190, 150),
		white = rgb(255, 255, 255),
		pink = rgb(255, 140, 175),
		eye = EYE,
	},
	4,
	function(add, mirror)
		mirror(b(0.2, 0, 1.2, 1.3, 1, 1.6, "fur")) -- front feet
		mirror(b(0.2, 0, 3.6, 1.3, 1, 1.8, "fur")) -- back feet
		add(b(0, 1, 1, 4, 3, 4.5, "fur")) -- body
		add(b(0.5, 2.2, -1.5, 3, 3, 3, "fur")) -- head
		mirror(b(0.7, 5.2, -0.6, 1, 3, 0.9, "fur")) -- ears
		mirror(b(0.9, 5.6, -0.65, 0.6, 2.4, 0.1, "pink")) -- inner ears
		mirror(b(0.85, 3.6, -1.6, 0.5, 0.6, 0.1, "eye"))
		add(b(1.7, 2.9, -1.65, 0.6, 0.45, 0.2, "pink")) -- nose
		add(b(1.4, 2.4, 5.5, 1.2, 1.2, 1, "white")) -- tail
	end
)

VoxelArt.Animals.Chicken = layout(
	{
		white = rgb(255, 255, 250),
		wing = rgb(235, 232, 225),
		red = rgb(240, 45, 45),
		beak = rgb(255, 180, 30),
		eye = EYE,
	},
	4,
	function(add, mirror)
		mirror(b(1, 0, 1.6, 0.5, 1.5, 0.5, "beak")) -- legs
		mirror(b(0.8, 0, 1.1, 0.9, 0.3, 0.8, "beak")) -- toes
		add(b(0, 1.5, 0, 4, 3, 4, "white")) -- body
		mirror(b(-0.4, 2, 0.6, 0.4, 2, 2.8, "wing"))
		add(b(1, 3.5, 4, 2, 2.2, 1, "white")) -- tail
		add(b(0.75, 4, -1, 2.5, 2.5, 2.5, "white")) -- head
		add(b(1.5, 6.5, -0.6, 1, 1, 1.6, "red")) -- comb
		add(b(1.5, 4.9, -1.8, 1, 0.8, 0.8, "beak"))
		add(b(1.7, 4.1, -1.3, 0.6, 0.8, 0.4, "red")) -- wattle
		mirror(b(0.95, 5.4, -1.1, 0.45, 0.5, 0.1, "eye"))
	end
)

VoxelArt.Animals.Sheep = layout(
	{
		wool = rgb(255, 255, 255),
		wool2 = rgb(240, 240, 245),
		dark = rgb(45, 40, 50),
		eyeWhite = rgb(255, 255, 255),
		eye = EYE,
	},
	5,
	function(add, mirror)
		mirror(b(0.5, 0, 1, 1, 2, 1, "dark")) -- front legs
		mirror(b(0.5, 0, 4.5, 1, 2, 1, "dark")) -- back legs
		add(b(0, 2, 0, 5, 3.5, 6.5, "wool")) -- body
		add(b(0.5, 5.5, 0.5, 4, 0.7, 5.5, "wool2")) -- fluffy top
		add(b(1, 2.8, -2, 3, 3, 2.5, "dark")) -- head
		add(b(1.2, 5.5, -1.6, 2.6, 0.8, 1.6, "wool")) -- wool tuft
		mirror(b(0.2, 4.4, -1.2, 1, 0.6, 1, "dark")) -- ears
		mirror(b(1.4, 4.2, -2.1, 0.7, 0.7, 0.1, "eyeWhite"))
		mirror(b(1.6, 4.3, -2.15, 0.35, 0.45, 0.1, "eye"))
	end
)

VoxelArt.Animals.Pig = layout(
	{
		pink = rgb(255, 165, 185),
		snout = rgb(255, 120, 150),
		dark = rgb(120, 50, 70),
		eye = EYE,
	},
	4,
	function(add, mirror)
		mirror(b(0.4, 0, 0.6, 1, 1.2, 1, "pink")) -- front legs
		mirror(b(0.4, 0, 4.4, 1, 1.2, 1, "pink")) -- back legs
		add(b(0, 1.2, 0, 4, 3, 6, "pink")) -- body
		add(b(0.5, 1.6, -2.2, 3, 2.8, 2.4, "pink")) -- head
		add(b(1.1, 2, -2.8, 1.8, 1.2, 0.7, "snout"))
		mirror(b(1.4, 2.4, -2.85, 0.35, 0.45, 0.1, "dark")) -- nostrils
		mirror(b(0.6, 4.4, -1.6, 0.9, 0.6, 0.9, "snout")) -- ears
		mirror(b(1, 3.4, -2.25, 0.4, 0.45, 0.1, "eye"))
		add(b(1.75, 3.2, 6, 0.5, 0.5, 0.6, "snout")) -- tail
	end
)

VoxelArt.Animals.Fox = layout(
	{
		orange = rgb(255, 120, 30),
		white = rgb(255, 250, 240),
		dark = rgb(50, 35, 35),
		eye = EYE,
	},
	3,
	function(add, mirror)
		mirror(b(0.3, 0, 0.8, 0.8, 1.5, 0.8, "dark")) -- front legs
		mirror(b(0.3, 0, 4.2, 0.8, 1.5, 0.8, "dark")) -- back legs
		add(b(0, 1.5, 0, 3, 2.2, 5.5, "orange")) -- body
		add(b(0.5, 1.4, -0.1, 2, 1.4, 1, "white")) -- chest
		add(b(0.25, 2.6, -2.2, 2.5, 2.2, 2.4, "orange")) -- head
		add(b(0.9, 2.6, -3, 1.2, 1, 1, "white")) -- snout
		add(b(1.25, 3.2, -3.1, 0.5, 0.4, 0.2, "dark")) -- nose
		mirror(b(0.35, 4.8, -1.4, 0.8, 1.2, 0.6, "orange")) -- ears
		mirror(b(0.6, 3.8, -2.25, 0.4, 0.45, 0.1, "eye"))
		add(b(0.9, 2.3, 5.5, 1.2, 1.2, 2.5, "orange")) -- tail
		add(b(0.9, 2.3, 8, 1.2, 1.2, 1, "white")) -- tail tip
	end
)

-- Owl: sculpted on a dense grid (VoxelSculpt), then merged into boxes.
local owlGrid, owlColors = (function(): (VoxelSculpt.Grid, { [string]: Color3 })
	local S = VoxelSculpt
	local W, H, D = 20, 27, 16
	local g = S.new(W, H, D)
	local cx = W / 2

	-- Shapes
	S.ellipsoid(g, Vector3.new(cx, 9.5, 8), Vector3.new(7, 8, 6), "brown") -- body
	S.ellipsoid(g, Vector3.new(cx, 18.5, 7.5), Vector3.new(7.5, 6.5, 6), "brown") -- head
	S.ellipsoid(g, Vector3.new(2.6, 10, 9), Vector3.new(1.7, 6.5, 4.5), "wing") -- left wing
	S.ellipsoid(g, Vector3.new(W - 2.6, 10, 9), Vector3.new(1.7, 6.5, 4.5), "wing") -- right wing
	S.box(g, 8, 1, 13, 4, 3, 3, "darkBrown") -- tail
	S.box(g, 6, 0, 2, 3, 2, 3, "beak") -- left foot
	S.box(g, W - 9, 0, 2, 3, 2, 3, "beak") -- right foot
	S.box(g, 3, 23, 6, 3, 2, 3, "darkBrown") -- ear tufts
	S.box(g, 2, 25, 6, 2, 1, 2, "darkBrown")
	S.box(g, W - 6, 23, 6, 3, 2, 3, "darkBrown")
	S.box(g, W - 4, 25, 6, 2, 1, 2, "darkBrown")

	-- Tones: darker back, light crown, lighter wing tips with feather rows
	S.paint(g, function(_x, y, z, c)
		if c == "brown" then
			if z >= 12 then
				return "darkBrown"
			elseif y >= 24 then
				return "lightBrown" -- crown
			end
		elseif c == "wing" then
			if y % 3 == 0 then
				return if y <= 7 then "lightBrown" else "darkBrown" -- feather rows
			end
		end
		return nil
	end)

	-- Belly: cream front with a chevron spot pattern
	for y = 3, 13 do
		for x = 0, W - 1 do
			if math.abs(x + 0.5 - cx) <= 4.6 - math.abs(y - 8) * 0.25 then
				local fz = S.frontZ(g, x, y)
				if fz then
					local spot = y % 3 == 1 and (x + y // 3) % 3 == 0
					S.set(g, x, y, fz, if spot then "spot" else "cream")
					S.set(g, x, y, fz + 1, "cream")
				end
			end
		end
	end

	-- Face: two cream discs, big yellow eyes that stick out a cell, pupils, shine
	local eyes = { Vector2.new(6, 18), Vector2.new(W - 6, 18) }
	for y = 13, 23 do
		for x = 0, W - 1 do
			local p = Vector2.new(x + 0.5, y + 0.5)
			local d = math.min((p - eyes[1]).Magnitude, (p - eyes[2]).Magnitude)
			local fz = S.frontZ(g, x, y)
			if fz and d < 3.7 then
				S.set(g, x, y, fz, "cream")
				if d < 2.5 then
					S.set(g, x, y, fz - 1, if d < 1 then "eye" else "yellow")
				end
			end
		end
	end
	for _, e in eyes do -- shine: the pupil's top-left cell
		local x, y = math.floor(e.X) - 1, math.floor(e.Y)
		local fz = S.frontZ(g, x, y)
		if fz then
			S.set(g, x, y, fz, "shine")
		end
	end
	-- Brows: slanted dark cells above each eye
	for _, cell in { { 4, 21 }, { 5, 22 }, { 6, 22 }, { 7, 22 }, { 8, 21 } } do
		for _, x in { cell[1], W - 1 - cell[1] } do
			local fz = S.frontZ(g, x, cell[2])
			if fz then
				S.set(g, x, cell[2], fz, "darkBrown")
			end
		end
	end
	-- Beak: a two-wide wedge between the eyes
	for _, cell in { { 16, 1 }, { 15, 2 }, { 14, 1 } } do
		local y, out = cell[1], cell[2]
		for x = cx - 1, cx do
			local fz = S.frontZ(g, x, y) or 2
			for k = 1, out do
				S.set(g, x, y, fz - k, "beak")
			end
		end
	end

	S.mirrorX(g)
	return g,
		{
			brown = rgb(165, 105, 55),
			darkBrown = rgb(110, 66, 34),
			lightBrown = rgb(205, 150, 90),
			wing = rgb(135, 85, 45),
			cream = rgb(250, 218, 160),
			spot = rgb(200, 140, 80),
			yellow = rgb(255, 205, 40),
			beak = rgb(255, 150, 30),
			eye = EYE,
			shine = rgb(255, 255, 255),
		}
end)()
VoxelArt.Animals.Owl = VoxelSculpt.toLayout(owlGrid, owlColors, OWL_VOXEL, "brown")
VoxelArt.Field.Owl = VoxelSculpt.toLayout(
	VoxelSculpt.downsample(owlGrid, FIELD_LOD, FIELD_LOD_FILL, FIELD_LOD_KEEP),
	owlColors,
	OWL_VOXEL * FIELD_LOD,
	"brown"
)

VoxelArt.Animals.GoldenDeer = layout(
	{
		gold = rgb(255, 200, 40),
		darkGold = rgb(215, 150, 20),
		cream = rgb(255, 240, 190),
		antler = rgb(255, 250, 220),
		dark = rgb(90, 55, 20),
		eye = EYE,
	},
	3.5,
	function(add, mirror)
		mirror(b(0.3, 0, 0.5, 0.8, 2.5, 0.8, "darkGold")) -- front legs
		mirror(b(0.3, 0, 5.2, 0.8, 2.5, 0.8, "darkGold")) -- back legs
		add(b(0, 2.5, 0, 3.5, 2.2, 6.5, "gold")) -- body
		add(b(0.5, 2.3, 1, 2.5, 0.4, 4.5, "cream")) -- belly
		add(b(1, 4, -0.5, 1.5, 2.2, 1.5, "gold")) -- neck
		add(b(0.6, 5.6, -2, 2.3, 1.8, 2.6, "gold")) -- head
		add(b(1.05, 5.6, -2.7, 1.4, 1.1, 0.8, "cream")) -- snout
		add(b(1.5, 6.3, -2.8, 0.5, 0.4, 0.2, "dark")) -- nose
		mirror(b(0.8, 6.6, -2.05, 0.4, 0.45, 0.1, "eye"))
		mirror(b(0.7, 7.4, -1, 0.4, 1.6, 0.4, "antler"))
		mirror(b(0.1, 8.4, -1, 0.6, 0.4, 0.4, "antler"))
		mirror(b(0.1, 8.8, -1, 0.4, 0.9, 0.4, "antler"))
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
