--!strict
-- Our own simple drawn icons (SCOPE §10: nothing copied), built from frames,
-- UICorner and UIStroke. Each icon fills a square frame; size and position
-- the returned frame. Coordinates below are fractions of that square.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)

local Icons = {}

export type Kind = "Coin" | "Income" | "Cart" | "Book" | "Clipboard" | "Clover" | "Boomerang"

local OUTLINE = 2.5 -- px black outline on icon shapes

type ShapeOptions = {
	Round: number?, -- corner radius as a fraction of the short side (0.5 = circle/pill)
	Rotation: number?,
	Stroke: boolean?, -- black outline (default true)
	Bottom: Color3?, -- vertical gradient to this colour
	Z: number?,
}

local function shape(
	parent: GuiObject,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	options: ShapeOptions?
): Frame
	local o: ShapeOptions = options or {}
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = o.Rotation or 0
	f.ZIndex = parent.ZIndex + (o.Z or 1)
	if o.Round and o.Round > 0 then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(o.Round, 0)
		c.Parent = f
	end
	if o.Bottom then
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(color, o.Bottom)
		g.Rotation = 90
		g.Parent = f
	end
	if o.Stroke ~= false then
		local s = Instance.new("UIStroke")
		s.Color = Config.UIStyle.OutlineColor
		s.Thickness = OUTLINE
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = f
	end
	f.Parent = parent
	return f
end

local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(60, 50, 70)

local DRAW: { [Kind]: (root: Frame) -> () } = {
	Coin = function(root)
		shape(
			root,
			0.5,
			0.5,
			0.9,
			0.9,
			Color3.fromRGB(255, 225, 70),
			{ Round = 0.5, Bottom = Color3.fromRGB(235, 150, 20) }
		)
		shape(root, 0.5, 0.5, 0.6, 0.6, Color3.fromRGB(255, 205, 50), { Round = 0.5, Stroke = false, Z = 2 })
		local dollar = UIStyle.label("$")
		dollar.AnchorPoint = Vector2.new(0.5, 0.5)
		dollar.Position = UDim2.fromScale(0.5, 0.52)
		dollar.Size = UDim2.fromScale(0.6, 0.6)
		dollar.ZIndex = root.ZIndex + 3
		dollar.Parent = root
	end,
	Income = function(root)
		shape(
			root,
			0.5,
			0.5,
			0.9,
			0.9,
			Color3.fromRGB(120, 235, 95),
			{ Round = 0.5, Bottom = Color3.fromRGB(35, 160, 50) }
		)
		-- Up arrow: shaft + two head bars
		shape(root, 0.5, 0.58, 0.17, 0.46, WHITE, { Round = 0.5, Stroke = false, Z = 2 })
		shape(root, 0.39, 0.38, 0.17, 0.4, WHITE, { Round = 0.5, Stroke = false, Rotation = 45, Z = 2 })
		shape(root, 0.61, 0.38, 0.17, 0.4, WHITE, { Round = 0.5, Stroke = false, Rotation = -45, Z = 2 })
	end,
	Cart = function(root)
		shape(root, 0.15, 0.24, 0.26, 0.09, WHITE, { Round = 0.5, Rotation = 18 })
		shape(root, 0.55, 0.5, 0.66, 0.38, WHITE, { Round = 0.15, Z = 2 })
		for _, x in { 0.44, 0.66 } do
			shape(root, x, 0.5, 0.06, 0.26, INK, { Stroke = false, Z = 3 })
		end
		for _, x in { 0.36, 0.74 } do
			shape(root, x, 0.82, 0.18, 0.18, INK, { Round = 0.5, Z = 3 })
		end
	end,
	Book = function(root)
		shape(root, 0.5, 0.53, 0.92, 0.72, Color3.fromRGB(235, 70, 70), { Round = 0.12 })
		shape(root, 0.29, 0.48, 0.38, 0.6, WHITE, { Round = 0.1, Z = 2 })
		shape(root, 0.71, 0.48, 0.38, 0.6, WHITE, { Round = 0.1, Z = 2 })
		for i = 0, 2 do
			local y = 0.36 + i * 0.12
			shape(root, 0.29, y, 0.24, 0.05, INK, { Stroke = false, Z = 3 })
			shape(root, 0.71, y, 0.24, 0.05, INK, { Stroke = false, Z = 3 })
		end
	end,
	Clipboard = function(root)
		shape(
			root,
			0.5,
			0.54,
			0.72,
			0.84,
			Color3.fromRGB(190, 125, 65),
			{ Round = 0.12, Bottom = Color3.fromRGB(150, 90, 45) }
		)
		shape(root, 0.5, 0.58, 0.54, 0.64, WHITE, { Round = 0.06, Z = 2 })
		for i = 0, 2 do
			local y = 0.44 + i * 0.15
			shape(root, 0.33, y, 0.08, 0.08, Color3.fromRGB(60, 190, 70), { Round = 0.5, Stroke = false, Z = 3 })
			shape(root, 0.56, y, 0.3, 0.06, INK, { Round = 0.5, Stroke = false, Z = 3 })
		end
		shape(root, 0.5, 0.15, 0.36, 0.14, Color3.fromRGB(170, 175, 190), { Round = 0.3, Z = 3 })
	end,
	Clover = function(root)
		shape(root, 0.68, 0.84, 0.09, 0.32, Color3.fromRGB(40, 140, 50), { Round = 0.5, Rotation = -30 })
		local leaf = Color3.fromRGB(90, 215, 90)
		local dark = Color3.fromRGB(40, 160, 55)
		for _, p in { { 0.32, 0.32 }, { 0.68, 0.32 }, { 0.32, 0.64 }, { 0.68, 0.64 } } do
			shape(root, p[1], p[2], 0.42, 0.42, leaf, { Round = 0.5, Bottom = dark, Z = 2 })
		end
		shape(root, 0.5, 0.48, 0.16, 0.16, Color3.fromRGB(255, 240, 120), { Round = 0.5, Stroke = false, Z = 3 })
	end,
	Boomerang = function(root)
		local top = Color3.fromRGB(140, 220, 255)
		local bottom = Color3.fromRGB(30, 120, 220)
		shape(root, 0.34, 0.55, 0.22, 0.8, top, { Round = 0.5, Rotation = 38, Bottom = bottom })
		shape(root, 0.66, 0.55, 0.22, 0.8, top, { Round = 0.5, Rotation = -38, Bottom = bottom })
		shape(root, 0.5, 0.26, 0.2, 0.2, Color3.fromRGB(120, 255, 255), { Round = 0.5, Z = 2 })
	end,
}

-- New icon in a transparent square frame (fills its parent by default).
function Icons.make(kind: Kind, zIndex: number?): Frame
	local root = Instance.new("Frame")
	root.Name = kind .. "Icon"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = zIndex or 2
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = root
	DRAW[kind](root)
	return root
end

return Icons
