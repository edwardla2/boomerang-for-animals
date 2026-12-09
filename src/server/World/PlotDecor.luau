--!strict
-- Plot decoration round the pen (polish step 5): a stone path from the
-- platform to the tower, two flower beds, bushes, two voxel trees and two
-- lamp posts. Chunky voxel pieces in bright flat colours, no collision.
-- Settings live in Config.PlotDecor; it stops adding pieces past MaxParts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local PlotDecor = {}

-- Builds the decor for one plot. `penFloor` is the plot's pen floor part; the
-- tower stands Pen.TowerBack studs behind its centre. Returns the part count.
function PlotDecor.build(penFloor: BasePart, platform: BasePart, parent: Instance): number
	local d = Config.PlotDecor
	local pen = Config.Pen
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	local count = 0

	local function block(size: Vector3, position: Vector3, color: Color3, material: Enum.Material?): Part?
		if count >= d.MaxParts then
			return nil
		end
		count += 1
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = CFrame.new(position)
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = folder
		return p
	end

	local floorTop = penFloor.Position.Y + penFloor.Size.Y / 2
	local cx = penFloor.Position.X
	local frontZ = penFloor.Position.Z + penFloor.Size.Z / 2 -- pen edge toward the platform (+Z)
	local towerFront = penFloor.Position.Z - pen.TowerBack + pen.Depth * pen.CubeSize / 2
	local platformBack = platform.Position.Z - platform.Size.Z / 2
	local towerHalf = pen.Columns * pen.CubeSize / 2

	-- Stone path: checkered stones from the platform's back edge to the tower front.
	local tile = d.PathTile
	local z = platformBack - tile / 2
	local n = 0
	while z > towerFront + tile / 2 do
		for i = 0, math.floor(d.PathWidth / tile) - 1 do
			local x = cx - d.PathWidth / 2 + (i + 0.5) * tile
			local y = (if z > frontZ then penFloor.Position.Y - penFloor.Size.Y / 2 else floorTop) + 0.1
			block(
				Vector3.new(tile - 0.15, 0.2, tile - 0.15),
				Vector3.new(x, y, z),
				if (i + n) % 2 == 0 then d.PathColor else d.PathColorB
			)
		end
		z -= tile
		n += 1
	end

	-- Flower beds either side of the path, in front of the tower.
	local bedZ = (frontZ + towerFront) / 2
	for _, side in { -1, 1 } do
		local bx = cx + side * (d.PathWidth / 2 + d.BedSize.X / 2 + 1.5)
		block(d.BedSize, Vector3.new(bx, floorTop + d.BedSize.Y / 2, bedZ), d.BedColor)
		for f = 0, 3 do
			local fx = bx - d.BedSize.X / 2 + 1 + f * (d.BedSize.X - 2) / 3
			local color = d.FlowerColors[(f + (if side > 0 then 2 else 0)) % #d.FlowerColors + 1]
			block(Vector3.new(0.3, 1, 0.3), Vector3.new(fx, floorTop + d.BedSize.Y + 0.5, bedZ), d.BushColor)
			block(Vector3.new(1, 0.8, 1), Vector3.new(fx, floorTop + d.BedSize.Y + 1.3, bedZ), color)
		end
	end

	-- Bushes: chunky two-tone clusters at the front corners of the pen.
	local halfX = penFloor.Size.X / 2
	for _, side in { -1, 1 } do
		local bx = cx + side * (halfX - 3)
		block(Vector3.new(4, 2.6, 4), Vector3.new(bx, floorTop + 1.3, frontZ - 3), d.BushColor)
		block(Vector3.new(2.6, 1.6, 2.6), Vector3.new(bx - side * 0.6, floorTop + 3.1, frontZ - 3.2), d.BushColorB)
	end

	-- Voxel trees behind the tower's back corners.
	local backZ = penFloor.Position.Z - penFloor.Size.Z / 2
	for _, side in { -1, 1 } do
		local tx = cx + side * (towerHalf + 6)
		local tz = backZ + 4
		local h = d.TreeHeight
		block(Vector3.new(1.6, h * 0.55, 1.6), Vector3.new(tx, floorTop + h * 0.275, tz), d.TrunkColor)
		block(Vector3.new(7, 3.5, 7), Vector3.new(tx, floorTop + h * 0.55 + 1.5, tz), d.LeafColor)
		block(Vector3.new(5, 3, 5), Vector3.new(tx, floorTop + h * 0.55 + 4.5, tz), d.LeafColorB)
		block(Vector3.new(2.8, 2, 2.8), Vector3.new(tx, floorTop + h * 0.55 + 6.8, tz), d.LeafColor)
	end

	-- Lamp posts at the platform's back corners, lighting the path.
	for _, side in { -1, 1 } do
		local lx = platform.Position.X + side * (platform.Size.X / 2 - 1.5)
		local lz = platformBack - 2
		local h = d.LampHeight
		local groundY = penFloor.Position.Y - penFloor.Size.Y / 2
		block(Vector3.new(1.4, 0.6, 1.4), Vector3.new(lx, groundY + 0.3, lz), d.LampColor)
		block(Vector3.new(0.6, h, 0.6), Vector3.new(lx, groundY + h / 2, lz), d.LampColor)
		local lamp =
			block(Vector3.new(1.4, 1.4, 1.4), Vector3.new(lx, groundY + h + 0.7, lz), d.LampGlow, Enum.Material.Neon)
		block(Vector3.new(1.8, 0.4, 1.8), Vector3.new(lx, groundY + h + 1.6, lz), d.LampColor)
		if lamp then
			local light = Instance.new("PointLight")
			light.Color = d.LampGlow
			light.Brightness = 1.2
			light.Range = 14
			light.Shadows = false
			light.Parent = lamp
		end
	end

	folder.Parent = parent
	return count
end

return PlotDecor
