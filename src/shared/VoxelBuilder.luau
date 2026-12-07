--!strict
-- Builds a Model from a VoxelArt layout. The model's pivot (and its invisible
-- anchored "Root" PrimaryPart) sits at the centre of the layout's bounds; every
-- block is welded to Root, so moving the model moves one assembly.

local VoxelArt = require(script.Parent.VoxelArt)

local VoxelBuilder = {}

-- Studs per grid unit for a layout, given the base unit.
function VoxelBuilder.unitFor(layout: VoxelArt.Layout, baseUnit: number): number
	return baseUnit * (layout.Scale or 1)
end

-- Size in studs of a layout built with `unit`.
function VoxelBuilder.extents(layout: VoxelArt.Layout, unit: number): Vector3
	local lo, hi = VoxelArt.bounds(layout)
	return (hi - lo) * unit
end

function VoxelBuilder.build(layout: VoxelArt.Layout, unit: number, name: string?): Model
	local lo, hi = VoxelArt.bounds(layout)
	local centre = (lo + hi) / 2
	local model = Instance.new("Model")
	model.Name = name or "Voxel"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.identity
	root.Parent = model

	for _, block in layout.Blocks do
		local p = Instance.new("Part")
		p.Name = block.Color
		p.Size = block.Size * unit
		p.CFrame = CFrame.new((block.Min + block.Size / 2 - centre) * unit)
		p.Color = layout.Colors[block.Color] or Color3.new(1, 0, 1)
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
	end

	model.PrimaryPart = root
	model.WorldPivot = CFrame.identity
	return model
end

return VoxelBuilder
