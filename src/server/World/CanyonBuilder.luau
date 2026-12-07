--!strict
-- Snipe-style voxel canyon around every field (SCOPE §16). Stepped, checkered
-- cliffs fill the gap between neighbouring fields (one wall shared by both)
-- and the outer sides; voxel trees, bushes, flowers, rocks and per-zone
-- decorations sit on the step tops. Everything is decided by Config.Canyon and
-- each zone's Palette.Canyon. Plain blocks, no stud textures, decor without
-- collision: the instance budget is Canyon.MaxDecorPartsPerWall per wall.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Types = require(ReplicatedStorage.Shared.Types)

local CanyonBuilder = {}

-- One strip of cliff running the length of the field.
type Column = {
	MinX: number,
	MaxX: number,
	Bottom: number, -- lowest block (lower parts are hidden behind the step in front)
	Top: number,
	Tier: number, -- 1 = step 1, 2 = step 2, 3 = peak (indexes Canyon.DecorPerStep)
}

local function block(size: Vector3, position: Vector3, color: Color3, parent: Instance, collide: boolean): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.Position = position
	p.Color = color
	p.Material = Config.WorldStyle.BlockMaterial
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = collide
	p.CanQuery = collide
	p.CanTouch = false
	p.Parent = parent
	return p
end

-- Zone index for a plot-local Z (the lead-in belongs to zone 1).
local function zoneAt(z: number): number
	for i = 1, Config.World.ZoneCount do
		if z < Layout.zoneEnd(i) then
			return i
		end
	end
	return Config.World.ZoneCount
end

-- Columns for a wall whose field edges are at `leftEdge` (a field on the left
-- of the wall; nil = outer side) and `rightEdge` (field on the right; nil = outer).
local function columnsFor(leftEdge: number?, rightEdge: number?): { Column }
	local c = Config.Canyon
	local cols: { Column } = {}
	local function steps(edge: number, dir: number): number
		local x = edge
		local bottom = 0
		for tier, width in c.StepWidths do
			local a, b = x, x + dir * width
			table.insert(cols, {
				MinX = math.min(a, b),
				MaxX = math.max(a, b),
				Bottom = bottom,
				Top = c.StepHeights[tier],
				Tier = tier,
			})
			bottom = c.StepHeights[tier]
			x = b
		end
		return x
	end
	local peakBottom = c.StepHeights[#c.StepHeights]
	if leftEdge and rightEdge then
		local a = steps(leftEdge, 1)
		local b = steps(rightEdge, -1)
		table.insert(cols, { MinX = a, MaxX = b, Bottom = peakBottom, Top = c.PeakHeight, Tier = 3 })
	elseif leftEdge then
		local a = steps(leftEdge, 1)
		table.insert(cols, { MinX = a, MaxX = a + c.OuterPeakWidth, Bottom = peakBottom, Top = c.PeakHeight, Tier = 3 })
	elseif rightEdge then
		local b = steps(rightEdge, -1)
		table.insert(cols, { MinX = b - c.OuterPeakWidth, MaxX = b, Bottom = peakBottom, Top = c.PeakHeight, Tier = 3 })
	end
	return cols
end

---------------------------------------------------------------------------
-- Decorations: each builder places voxel blocks standing on `base` (top
-- surface point) and returns how many parts it made.
---------------------------------------------------------------------------
type Decor = (base: Vector3, rng: Random, palette: Types.CanyonPalette, parent: Instance) -> number

local function piece(size: Vector3, base: Vector3, offset: Vector3, color: Color3, parent: Instance)
	block(size, base + offset + Vector3.new(0, size.Y / 2, 0), color, parent, false)
end

local DECOR: { [string]: Decor } = {
	RoundTree = function(base, rng, palette, parent)
		local trunk = rng:NextNumber(3.5, 5.5)
		piece(Vector3.new(1.2, trunk, 1.2), base, Vector3.zero, Config.Canyon.TrunkColor, parent)
		piece(Vector3.new(4.5, 3.5, 4.5), base, Vector3.new(0, trunk, 0), palette.Leaf, parent)
		piece(Vector3.new(3, 2.2, 3), base, Vector3.new(0, trunk + 3.5, 0), palette.Leaf2, parent)
		return 3
	end,
	PineTree = function(base, rng, palette, parent)
		local trunk = rng:NextNumber(2, 3)
		piece(Vector3.new(1, trunk, 1), base, Vector3.zero, Config.Canyon.TrunkColor, parent)
		local y = trunk
		for i, edge in { 4.5, 3.4, 2.2 } do
			piece(
				Vector3.new(edge, 2.4, edge),
				base,
				Vector3.new(0, y, 0),
				if i % 2 == 1 then palette.Leaf else palette.Leaf2,
				parent
			)
			y += 2.2
		end
		return 4
	end,
	AcaciaTree = function(base, rng, palette, parent)
		local trunk = rng:NextNumber(4.5, 6)
		piece(Vector3.new(1, trunk, 1), base, Vector3.zero, Config.Canyon.TrunkColor, parent)
		piece(Vector3.new(6.5, 1.2, 5), base, Vector3.new(0, trunk, 0), palette.Leaf, parent)
		piece(Vector3.new(4, 0.9, 3), base, Vector3.new(0.6, trunk + 1.2, 0), palette.Leaf2, parent)
		return 3
	end,
	Bush = function(base, rng, palette, parent)
		local s = rng:NextNumber(2, 2.8)
		piece(Vector3.new(s, s * 0.75, s), base, Vector3.zero, palette.Leaf2, parent)
		piece(Vector3.new(s * 0.6, s * 0.6, s * 0.6), base, Vector3.new(s * 0.45, 0, s * 0.3), palette.Leaf, parent)
		return 2
	end,
	Flower = function(base, rng, palette, parent)
		local colors = Config.Canyon.FlowerColors
		local made = 0
		for i = 1, 2 do
			local off = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * (i - 1)
			local h = rng:NextNumber(0.8, 1.3)
			piece(Vector3.new(0.3, h, 0.3), base, off, palette.Leaf, parent)
			piece(
				Vector3.new(0.9, 0.6, 0.9),
				base,
				off + Vector3.new(0, h, 0),
				colors[rng:NextInteger(1, #colors)],
				parent
			)
			made += 2
		end
		return made
	end,
	Rock = function(base, rng, _palette, parent)
		local rocks = Config.Canyon.RockColors
		local s = rng:NextNumber(1.6, 2.6)
		piece(Vector3.new(s, s * 0.6, s * 0.8), base, Vector3.zero, rocks[1], parent)
		piece(Vector3.new(s * 0.5, s * 0.5, s * 0.5), base, Vector3.new(s * 0.4, 0, -s * 0.2), rocks[2], parent)
		return 2
	end,
	Mushroom = function(base, rng, _palette, parent)
		local h = rng:NextNumber(1, 1.8)
		piece(Vector3.new(0.6, h, 0.6), base, Vector3.zero, Color3.fromRGB(245, 235, 215), parent)
		piece(Vector3.new(2, 0.8, 2), base, Vector3.new(0, h, 0), Color3.fromRGB(230, 50, 45), parent)
		return 2
	end,
	Cactus = function(base, rng, palette, parent)
		local h = rng:NextNumber(3, 4.5)
		local green = Color3.fromRGB(70, 160, 70)
		piece(Vector3.new(1.2, h, 1.2), base, Vector3.zero, green, parent)
		piece(Vector3.new(0.7, 1.6, 0.7), base, Vector3.new(0.95, h * 0.45, 0), green, parent)
		piece(Vector3.new(0.7, 1.2, 0.7), base, Vector3.new(-0.95, h * 0.3, 0), palette.Leaf2, parent)
		return 3
	end,
}

local function pickKind(weights: { [string]: number }, rng: Random): string?
	local total = 0
	local kinds = {}
	for kind, weight in weights do
		if DECOR[kind] and weight > 0 then
			table.insert(kinds, kind)
			total += weight
		end
	end
	table.sort(kinds) -- stable order so the seed gives the same layout everywhere
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber(0, total)
	for _, kind in kinds do
		roll -= weights[kind]
		if roll <= 0 then
			return kind
		end
	end
	return kinds[#kinds]
end

-- Builds one wall (cliff blocks + decor) from `x` columns along the field's Z.
-- Returns the part count.
local function buildWall(name: string, columns: { Column }, parent: Instance): number
	local c, w = Config.Canyon, Config.World
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	local originZ = w.OriginZ
	local groundY = w.GroundY
	local size = c.BlockSize
	local length = Layout.zoneEnd(w.ZoneCount)
	local rows = math.ceil(length / size)
	local parts = 0

	for _, col in columns do
		local width = col.MaxX - col.MinX
		local cx = (col.MinX + col.MaxX) / 2
		for iz = 0, rows - 1 do
			local z0 = iz * size
			local z1 = math.min(z0 + size, length)
			local palette = Config.Zones[zoneAt((z0 + z1) / 2)].Palette.Canyon
			local iy = math.floor(col.Bottom / size)
			local y = col.Bottom
			while y < col.Top do
				local h = math.min(size, col.Top - y)
				local color = if (iz + iy + col.Tier) % 2 == 0 then palette.CliffA else palette.CliffB
				block(
					Vector3.new(width, h, z1 - z0),
					Vector3.new(cx, groundY + y + h / 2, originZ + (z0 + z1) / 2),
					color,
					folder,
					true
				)
				parts += 1
				y += h
				iy += 1
			end
		end
	end

	-- Decor on the step tops, per zone band, seeded per wall side / tier / zone.
	local decorParts = 0
	for ci, col in columns do
		for zoneIndex = 1, w.ZoneCount do
			local zone = Config.Zones[zoneIndex]
			local palette = zone.Palette.Canyon
			local z0 = if zoneIndex == 1 then 0 else Layout.zoneStart(zoneIndex)
			local z1 = Layout.zoneEnd(zoneIndex)
			local rng = Random.new(c.Seed * 1000 + ci * 37 + zoneIndex * 7 + col.Tier)
			local count = math.round((c.DecorPerStep[col.Tier] or 0) * (z1 - z0) / w.ZoneDepth)
			for _ = 1, count do
				local kind = pickKind(palette.Decor, rng)
				local margin = math.min(1.5, (col.MaxX - col.MinX) / 2)
				local x = rng:NextNumber(col.MinX + margin, col.MaxX - margin)
				local z = rng:NextNumber(z0 + 1, z1 - 1)
				if kind and decorParts < c.MaxDecorPartsPerWall then
					local base = Vector3.new(x, groundY + col.Top, originZ + z)
					decorParts += DECOR[kind](base, rng, palette, folder)
				end
			end
		end
	end
	return parts + decorParts
end

-- Builds every wall into a "Canyon" folder under `parent`. Returns the part count.
function CanyonBuilder.build(parent: Instance): number
	local w = Config.World
	local canyon = Instance.new("Folder")
	canyon.Name = "Canyon"
	canyon.Parent = parent
	local half = w.FieldWidth / 2
	local total = 0
	for i = 0, w.PlotCount do
		local left = if i >= 1 then Layout.plotOrigin(i).X + half else nil
		local right = if i < w.PlotCount then Layout.plotOrigin(i + 1).X - half else nil
		total += buildWall("Wall" .. i, columnsFor(left, right), canyon)
	end
	canyon:SetAttribute("PartCount", total)
	return total
end

return CanyonBuilder
