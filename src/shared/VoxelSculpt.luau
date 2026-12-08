--!strict
-- Dense voxel sculpting: fill a small 3D grid with shapes (ellipsoids, boxes),
-- paint it with rules, then merge same-colour voxels into as few boxes as
-- possible (greedy meshing). The result is a VoxelArt layout, so VoxelBuilder,
-- AnimalCatalog sizing, mutations and icons work unchanged.
-- Grid axes match VoxelArt: +X right, +Y up, -Z forward (face at low Z).

-- Same shape as VoxelArt.Block / VoxelArt.Layout (VoxelArt requires this module).
type Block = { Min: Vector3, Size: Vector3, Color: string }
type Layout = { Colors: { [string]: Color3 }, Blocks: { Block }, Scale: number? }

export type Grid = {
	W: number,
	H: number,
	D: number,
	Cells: { [number]: string }, -- index -> palette key
}

local VoxelSculpt = {}

local function index(g: Grid, x: number, y: number, z: number): number
	return (z * g.H + y) * g.W + x
end

local function inside(g: Grid, x: number, y: number, z: number): boolean
	return x >= 0 and y >= 0 and z >= 0 and x < g.W and y < g.H and z < g.D
end

function VoxelSculpt.new(w: number, h: number, d: number): Grid
	return { W = w, H = h, D = d, Cells = {} }
end

function VoxelSculpt.get(g: Grid, x: number, y: number, z: number): string?
	if not inside(g, x, y, z) then
		return nil
	end
	return g.Cells[index(g, x, y, z)]
end

-- color = nil clears the cell.
function VoxelSculpt.set(g: Grid, x: number, y: number, z: number, color: string?)
	if inside(g, x, y, z) then
		g.Cells[index(g, x, y, z)] = color
	end
end

-- Solid ellipsoid; cell centres (x+0.5 ...) are tested against it.
function VoxelSculpt.ellipsoid(g: Grid, c: Vector3, r: Vector3, color: string)
	for z = math.floor(c.Z - r.Z), math.ceil(c.Z + r.Z) do
		for y = math.floor(c.Y - r.Y), math.ceil(c.Y + r.Y) do
			for x = math.floor(c.X - r.X), math.ceil(c.X + r.X) do
				local dx = (x + 0.5 - c.X) / r.X
				local dy = (y + 0.5 - c.Y) / r.Y
				local dz = (z + 0.5 - c.Z) / r.Z
				if dx * dx + dy * dy + dz * dz <= 1 then
					VoxelSculpt.set(g, x, y, z, color)
				end
			end
		end
	end
end

-- Solid box from min corner (inclusive) with size in cells.
function VoxelSculpt.box(g: Grid, x0: number, y0: number, z0: number, w: number, h: number, d: number, color: string)
	for z = z0, z0 + d - 1 do
		for y = y0, y0 + h - 1 do
			for x = x0, x0 + w - 1 do
				VoxelSculpt.set(g, x, y, z, color)
			end
		end
	end
end

-- Repaint filled cells: fn(x, y, z, current) returns a new key or nil to keep.
function VoxelSculpt.paint(g: Grid, fn: (number, number, number, string) -> string?)
	for z = 0, g.D - 1 do
		for y = 0, g.H - 1 do
			for x = 0, g.W - 1 do
				local i = index(g, x, y, z)
				local c = g.Cells[i]
				if c then
					local n = fn(x, y, z, c)
					if n then
						g.Cells[i] = n
					end
				end
			end
		end
	end
end

-- The first filled cell seen from the front (lowest z) in column (x, y).
function VoxelSculpt.frontZ(g: Grid, x: number, y: number): number?
	for z = 0, g.D - 1 do
		if g.Cells[index(g, x, y, z)] then
			return z
		end
	end
	return nil
end

-- Mirror every filled cell with x < W/2 onto the right half (keeps both sides equal).
function VoxelSculpt.mirrorX(g: Grid)
	for z = 0, g.D - 1 do
		for y = 0, g.H - 1 do
			for x = 0, math.floor(g.W / 2) - 1 do
				g.Cells[index(g, g.W - 1 - x, y, z)] = g.Cells[index(g, x, y, z)]
			end
		end
	end
end

-- A coarser copy for distant / many-at-once use (field LOD): each k×k×k block
-- becomes one cell, filled when at least `fillRatio` of it is filled, coloured
-- by its most common key (ties favour keys listed first in `priority`, so small
-- features like eyes survive).
function VoxelSculpt.downsample(g: Grid, k: number, fillRatio: number, priority: { string }?): Grid
	local rank: { [string]: number } = {}
	for i, key in priority or {} do
		rank[key] = i
	end
	local out = VoxelSculpt.new(math.ceil(g.W / k), math.ceil(g.H / k), math.ceil(g.D / k))
	for z = 0, out.D - 1 do
		for y = 0, out.H - 1 do
			for x = 0, out.W - 1 do
				local counts: { [string]: number } = {}
				local filled, total = 0, 0
				for dz = 0, k - 1 do
					for dy = 0, k - 1 do
						for dx = 0, k - 1 do
							local sx, sy, sz = x * k + dx, y * k + dy, z * k + dz
							if inside(g, sx, sy, sz) then
								total += 1
								local c = g.Cells[index(g, sx, sy, sz)]
								if c then
									filled += 1
									counts[c] = (counts[c] or 0) + 1
								end
							end
						end
					end
				end
				if total > 0 and filled / total >= fillRatio then
					local best, bestScore = nil :: string?, -math.huge
					for c, n in counts do
						local score = n + (if rank[c] then 100 - rank[c] else 0)
						if score > bestScore then
							best, bestScore = c, score
						end
					end
					out.Cells[index(out, x, y, z)] = best
				end
			end
		end
	end
	return out
end

-- Hidden cells (all 6 neighbours filled) take `fill`, so the merge can make
-- bigger boxes through the inside.
local function fillHidden(g: Grid, fill: string)
	local hidden = {}
	for z = 1, g.D - 2 do
		for y = 1, g.H - 2 do
			for x = 1, g.W - 2 do
				local i = index(g, x, y, z)
				if
					g.Cells[i]
					and g.Cells[index(g, x + 1, y, z)]
					and g.Cells[index(g, x - 1, y, z)]
					and g.Cells[index(g, x, y + 1, z)]
					and g.Cells[index(g, x, y - 1, z)]
					and g.Cells[index(g, x, y, z + 1)]
					and g.Cells[index(g, x, y, z - 1)]
				then
					table.insert(hidden, i)
				end
			end
		end
	end
	for _, i in hidden do
		g.Cells[i] = fill
	end
end

-- Greedy merge into boxes. `voxel` = grid units per cell in the output layout.
function VoxelSculpt.toLayout(g: Grid, colors: { [string]: Color3 }, voxel: number, hiddenFill: string?): Layout
	if hiddenFill then
		g = { W = g.W, H = g.H, D = g.D, Cells = table.clone(g.Cells) }
		fillHidden(g, hiddenFill)
	end
	local used: { [number]: boolean } = {}
	local blocks: { Block } = {}
	local function free(x: number, y: number, z: number, c: string): boolean
		local i = index(g, x, y, z)
		return g.Cells[i] == c and not used[i]
	end
	for z = 0, g.D - 1 do
		for y = 0, g.H - 1 do
			for x = 0, g.W - 1 do
				local c = g.Cells[index(g, x, y, z)]
				if c and not used[index(g, x, y, z)] then
					local w = 1
					while x + w < g.W and free(x + w, y, z, c) do
						w += 1
					end
					local h = 1
					while y + h < g.H do
						local ok = true
						for xi = x, x + w - 1 do
							if not free(xi, y + h, z, c) then
								ok = false
								break
							end
						end
						if not ok then
							break
						end
						h += 1
					end
					local d = 1
					while z + d < g.D do
						local ok = true
						for yi = y, y + h - 1 do
							for xi = x, x + w - 1 do
								if not free(xi, yi, z + d, c) then
									ok = false
									break
								end
							end
							if not ok then
								break
							end
						end
						if not ok then
							break
						end
						d += 1
					end
					for zi = z, z + d - 1 do
						for yi = y, y + h - 1 do
							for xi = x, x + w - 1 do
								used[index(g, xi, yi, zi)] = true
							end
						end
					end
					table.insert(blocks, {
						Min = Vector3.new(x, y, z) * voxel,
						Size = Vector3.new(w, h, d) * voxel,
						Color = c,
					})
				end
			end
		end
	end
	return { Colors = colors, Blocks = blocks }
end

return VoxelSculpt
