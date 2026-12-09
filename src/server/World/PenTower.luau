--!strict
-- The lattice pen tower on each plot (SCOPE §4): stacked open voxel cubes,
-- Pen.Columns wide, growing upward with capacity. Each placed animal sits in
-- its own cube under a floating green $/s label. A wooden capacity sign
-- ("🐾 6 > 7" + red price pill) stands beside it. Faces +Z (toward the
-- throwing platform). Everything is rebuilt from data on change.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local AnimalLook = require(ReplicatedStorage.Shared.AnimalLook)
local CatchMath = require(ReplicatedStorage.Shared.CatchMath)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)

export type Placed = { Kind: string, Size: string, Mutation: string, Slot: number }

export type Tower = {
	Model: Model,
	Base: CFrame, -- centre of the tower's footprint at floor level, facing +Z
	Frame: Folder, -- lattice (rebuilt when capacity changes)
	Animals: Folder,
	PlacePrompt: ProximityPrompt,
	BuyPrompt: ProximityPrompt,
	SignText: TextLabel,
	SignPrice: TextLabel,
	Capacity: number,
}

local PenTower = {}

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Config.WorldStyle.BlockMaterial
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function perLevel(): number
	return Config.Pen.Columns * Config.Pen.Depth
end

local function levels(capacity: number): number
	return math.max(1, math.ceil(capacity / perLevel()))
end

-- Stud texture on a part's top face (beams, floors).
local function studs(p: BasePart)
	local tex = Instance.new("Texture")
	tex.Texture = Config.WorldStyle.StudTexture
	tex.Face = Enum.NormalId.Top
	tex.StudsPerTileU = Config.WorldStyle.StudSize * 2
	tex.StudsPerTileV = Config.WorldStyle.StudSize * 2
	tex.Parent = p
end

-- Centre of cube `slot` (1-based), in world space. Each level is Columns x
-- Depth cubes, front row (toward the platform, +Z) first, then upward.
function PenTower.slotCFrame(tower: Tower, slot: number): CFrame
	local pen = Config.Pen
	local index = (slot - 1) % perLevel()
	local level = (slot - 1) // perLevel()
	local col = index % pen.Columns
	local row = index // pen.Columns
	local x = (col - (pen.Columns - 1) / 2) * pen.CubeSize
	local z = ((pen.Depth - 1) / 2 - row) * pen.CubeSize
	local y = pen.BeamThickness + level * pen.CubeSize + pen.CubeSize / 2
	return tower.Base * CFrame.new(x, y, z)
end

-- Lattice frame: two-tone chunky posts and studded beams on every grid line,
-- a floor per level, and a cross lattice on the back and side faces (the
-- front stays open so you can see the animals).
local function buildFrame(tower: Tower)
	tower.Frame:ClearAllChildren()
	local pen = Config.Pen
	local c, t, lt = pen.CubeSize, pen.BeamThickness, pen.LatticeThickness
	local cols, depth, lv = pen.Columns, pen.Depth, levels(tower.Capacity)
	local width, deep, height = cols * c, depth * c, lv * c
	local base = tower.Base
	for i = 0, cols do
		for j = 0, depth do
			local x, z = -width / 2 + i * c, -deep / 2 + j * c
			part(
				"Post",
				Vector3.new(t * 1.3, height + t, t * 1.3),
				base * CFrame.new(x, (height + t) / 2, z),
				pen.BeamAccent,
				tower.Frame
			)
		end
	end
	for l = 0, lv do
		local y = t / 2 + l * c
		for j = 0, depth do
			studs(
				part(
					"BeamX",
					Vector3.new(width, t, t),
					base * CFrame.new(0, y, -deep / 2 + j * c),
					pen.BeamColor,
					tower.Frame
				)
			)
		end
		for i = 0, cols do
			studs(
				part(
					"BeamZ",
					Vector3.new(t, t, deep),
					base * CFrame.new(-width / 2 + i * c, y, 0),
					pen.BeamColor,
					tower.Frame
				)
			)
		end
		if l < lv then
			local slab =
				part("Slab", Vector3.new(width, t * 0.5, deep), base * CFrame.new(0, y, 0), pen.FloorColor, tower.Frame)
			slab.CanCollide = true
			studs(slab)
		end
	end
	for l = 0, lv - 1 do
		local y = t + l * c + c / 2
		-- Back face: a cross in every cube.
		for i = 0, cols - 1 do
			local x = -width / 2 + (i + 0.5) * c
			local at = base * CFrame.new(x, y, -deep / 2)
			part("Lattice", Vector3.new(c, lt, lt), at, pen.BeamColor, tower.Frame)
			part("Lattice", Vector3.new(lt, c, lt), at, pen.BeamColor, tower.Frame)
		end
		-- Side faces.
		for _, x in { -width / 2, width / 2 } do
			for j = 0, depth - 1 do
				local at = base * CFrame.new(x, y, -deep / 2 + (j + 0.5) * c)
				part("Lattice", Vector3.new(lt, lt, c), at, pen.BeamColor, tower.Frame)
				part("Lattice", Vector3.new(lt, c, lt), at, pen.BeamColor, tower.Frame)
			end
		end
	end
end

local function label(text: string, parent: BasePart, offsetY: number)
	local pen = Config.Pen
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "IncomeLabel"
	billboard.Size = UDim2.fromOffset(pen.LabelHeight * 6, pen.LabelHeight)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	billboard.MaxDistance = 120
	billboard.AlwaysOnTop = true -- readable through the lattice bars
	billboard:SetAttribute("LabelKind", "Income")
	CollectionService:AddTag(billboard, Config.WorldLabels.Tag)
	billboard.Parent = parent
	local l = UIStyle.worldText(text, pen.LabelColor, pen.LabelHeight)
	l.Parent = billboard
end

-- Re-place every pen animal.
function PenTower.setAnimals(tower: Tower, animals: { Placed })
	tower.Animals:ClearAllChildren()
	local pen = Config.Pen
	for _, a in animals do
		local def = AnimalCatalog.get(a.Kind)
		if not def or a.Slot < 1 or a.Slot > tower.Capacity then
			continue
		end
		local model = AnimalLook.build(def, a.Size, a.Mutation)
		local ext = AnimalLook.extents(def, a.Size)
		local fit = math.min(1, pen.AnimalFit * pen.CubeSize / math.max(ext.X, ext.Y, ext.Z))
		if fit < 1 then
			model:ScaleTo(model:GetScale() * fit)
		end
		local cube = PenTower.slotCFrame(tower, a.Slot)
		local floorY = -pen.CubeSize / 2 + pen.BeamThickness * 0.3
		-- Faces -Z by default: turn round to face the platform (+Z).
		model:PivotTo(cube * CFrame.new(0, floorY + ext.Y * fit / 2, 0) * CFrame.Angles(0, math.pi, 0))
		local root = model.PrimaryPart
		if root then
			label(
				"$" .. CatchMath.short(CatchMath.income(a.Kind, a.Size, a.Mutation)) .. "/s",
				root,
				ext.Y * fit / 2 + 1.2
			)
		end
		model.Parent = tower.Animals
	end
end

function PenTower.setCapacity(tower: Tower, capacity: number)
	tower.Capacity = capacity
	buildFrame(tower)
	local price = CatchMath.nextSlotPrice(capacity)
	if price then
		tower.SignText.Text = string.format("🐾 %d > %d", capacity, capacity + 1)
		tower.SignPrice.Text = "$" .. CatchMath.short(price)
		tower.BuyPrompt.Enabled = true
		tower.BuyPrompt.ObjectText = "$" .. CatchMath.short(price)
	else
		tower.SignText.Text = string.format("🐾 %d MAX", capacity)
		tower.SignPrice.Text = "MAX"
		tower.BuyPrompt.Enabled = false
	end
end

local function buildSign(tower: Tower, at: CFrame): (TextLabel, TextLabel, ProximityPrompt)
	local pen = Config.Pen
	local size = pen.SignSize
	local folder = tower.Model
	for _, x in { -size.X / 2 + 0.6, size.X / 2 - 0.6 } do
		part(
			"SignPost",
			Vector3.new(0.8, size.Y + 2, 0.8),
			at * CFrame.new(x, (size.Y + 2) / 2, 0),
			pen.SignColor,
			folder
		)
	end
	local board = part("SignBoard", size, at * CFrame.new(0, 2 + size.Y / 2, 0), pen.SignColor, folder)
	board.CanCollide = true
	local inner = part(
		"SignFace",
		Vector3.new(size.X - 1, size.Y - 1, 0.2),
		board.CFrame * CFrame.new(0, 0, -(size.Z / 2 + 0.1)),
		pen.SignBoardColor,
		folder
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = inner
	-- The face sits on the board's -Z (Front) side; the board is turned to face the platform.
	local text = UIStyle.label("🐾 6 > 7", { Height = 110 } :: any)
	text.Size = UDim2.fromScale(0.95, 0.5)
	text.Position = UDim2.fromScale(0.025, 0.04)
	text.TextScaled = true
	text.Parent = gui
	local price = UIStyle.pill("Primary", "$500", UDim2.fromScale(0.8, 0.36))
	price.Root.Position = UDim2.fromScale(0.1, 0.58)
	price.Root.Parent = gui
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyCube"
	prompt.ActionText = "Buy cube"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = pen.PlacePromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by PromptController
	prompt.Parent = board
	return text, price.Label, prompt
end

-- Builds an empty tower centred at `floorCenter` (pen floor top), plus its sign.
function PenTower.build(floorCenter: Vector3, capacity: number, parent: Instance): Tower
	local pen = Config.Pen
	local model = Instance.new("Model")
	model.Name = "PenTower"
	local frame = Instance.new("Folder")
	frame.Name = "Frame"
	frame.Parent = model
	local animals = Instance.new("Folder")
	animals.Name = "Animals"
	animals.Parent = model

	local base = CFrame.new(floorCenter)
	local anchor = part(
		"PlaceAnchor",
		Vector3.new(pen.Columns * pen.CubeSize, 1, 1),
		base * CFrame.new(0, 0.5, pen.Depth * pen.CubeSize / 2 + 1),
		pen.BeamColor,
		model
	)
	anchor.Transparency = 1
	local place = Instance.new("ProximityPrompt")
	place.Name = "Place"
	place.ActionText = "Place"
	place.ObjectText = ""
	place.KeyboardKeyCode = Enum.KeyCode.F
	place.HoldDuration = 0
	place.MaxActivationDistance = pen.PlacePromptDistance
	place.RequiresLineOfSight = false
	place.Enabled = false -- the owner's client shows it while carrying
	place.Style = Enum.ProximityPromptStyle.Custom -- drawn by PromptController
	place.Parent = anchor

	local tower: Tower = {
		Model = model,
		Base = base,
		Frame = frame,
		Animals = animals,
		PlacePrompt = place,
		BuyPrompt = nil :: any,
		SignText = nil :: any,
		SignPrice = nil :: any,
		Capacity = capacity,
	}
	-- Sign to the right of the tower (seen from the platform), facing +Z.
	local signAt = base
		* CFrame.new(pen.Columns * pen.CubeSize / 2 + pen.SignSize.X / 2 + 2, 0, pen.Depth * pen.CubeSize / 2 + 1)
		* CFrame.Angles(0, math.pi, 0)
	tower.SignText, tower.SignPrice, tower.BuyPrompt = buildSign(tower, signAt)
	PenTower.setCapacity(tower, capacity)
	model.Parent = parent
	return tower
end

return PenTower
