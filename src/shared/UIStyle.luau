--!strict
-- The one UI look (SCOPE §10): the standard Roblox simulator style, built from
-- Roblox built-ins only (UICorner, UIGradient, UIStroke, frames). Every screen
-- and world label uses these helpers; all colours and sizes are in Config.UIStyle.
--
--   text / label        FredokaOne, white, thick round black outline scaled with text size
--   worldText           coloured outlined text for signs and tags (no boards)
--   labelValue          RichText "LABEL: VALUE" with the value coloured
--   button / pill       gradient pill with a darker border and bottom lip; shrinks when pressed
--   bar / setBar        dark rounded track, black stroke, bright gradient fill, text inside
--   badge / countPill   gradient pill with an icon over the left edge; small dark count pill
--   popup               coloured outlined text that pops in, floats up and fades
-- Server code may use text/worldText (they don't need rendering); the rest is client UI.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local UIStyle = {}

export type Variant = string -- key into Config.UIStyle.Buttons ("Primary", "Secondary", "Shop", ...)

export type TextOptions = {
	Color: Color3?,
	World: boolean?, -- use the world-text outline weights
	Height: number?, -- px: fixed text height to size the outline from (server-built labels)
}

export type Pill = {
	Root: Frame, -- holder (transparent); size and position this
	Content: Frame, -- scaled when pressed
	Face: Frame,
	Lip: Frame,
	Label: TextLabel,
}

export type Button = {
	Button: TextButton, -- transparent hit area; size, position, Activated here
	Content: Frame,
	Face: Frame,
	Lip: Frame,
	Label: TextLabel,
}

export type Bar = {
	Track: Frame,
	Fill: Frame,
	Gradient: UIGradient,
	Label: TextLabel,
	Vertical: boolean,
}

local function style()
	return Config.UIStyle
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function verticalGradient(parent: Instance, top: Color3, bottom: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90 -- sequence start at the top
	g.Parent = parent
	return g
end

local function border(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

-- Outline thickness for text `height` px tall.
function UIStyle.strokeFor(height: number, world: boolean?): number
	local s = style()
	if world then
		return math.clamp(height * s.WorldStrokeRatio, s.WorldStrokeMin, s.WorldStrokeMax)
	end
	return math.clamp(height * s.TextStrokeRatio, s.TextStrokeMin, s.TextStrokeMax)
end

-- Applies the text look to an existing label/button and returns its outline.
-- Without a fixed Height the outline follows the rendered text size.
function UIStyle.text(label: TextLabel | TextButton, options: TextOptions?): UIStroke
	local s = style()
	local opts: TextOptions = options or {}
	label.Font = s.Font
	label.TextColor3 = opts.Color or s.TextColor
	label.TextStrokeTransparency = 1 -- no shadow / legacy stroke
	local stroke = label:FindFirstChild("TextOutline")
	if not (stroke and stroke:IsA("UIStroke")) then
		stroke = Instance.new("UIStroke")
		stroke.Name = "TextOutline"
	end
	local outline = stroke :: UIStroke
	outline.Color = s.OutlineColor
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.LineJoinMode = Enum.LineJoinMode.Round
	outline.Parent = label
	local fixed = opts.Height
	if fixed then
		outline.Thickness = UIStyle.strokeFor(fixed, opts.World)
	else
		local function fit()
			local h = label.TextBounds.Y
			if h <= 0 then
				h = label.AbsoluteSize.Y
			end
			outline.Thickness = UIStyle.strokeFor(h, opts.World)
		end
		label:GetPropertyChangedSignal("TextBounds"):Connect(fit)
		fit()
	end
	return outline
end

-- New transparent, scaled, styled TextLabel filling its parent.
function UIStyle.label(text: string, options: TextOptions?): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	UIStyle.text(label, options)
	return label
end

-- World text (zone signs, rarity tags, spot label): coloured, outlined, no board.
function UIStyle.worldText(text: string, color: Color3, height: number?): TextLabel
	return UIStyle.label(text, { Color = color, World = true, Height = height })
end

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.round(color.R * 255),
		math.round(color.G * 255),
		math.round(color.B * 255)
	)
end

-- RichText for a label/value pair: label white, value coloured ("RANGE: 725K").
-- Set RichText = true on the label that shows it.
function UIStyle.labelValue(labelText: string, value: string, valueColor: Color3?): string
	return string.format('%s: <font color="%s">%s</font>', labelText, hex(valueColor or style().ValueColor), value)
end

---------------------------------------------------------------------------
-- Small screens (client UI): one scale for every screen element
---------------------------------------------------------------------------

-- Viewport height / Hud.ReferenceHeight, clamped to [Hud.MinScale, 1].
function UIStyle.screenScale(): number
	local h = Config.Hud
	local camera = Workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else h.ReferenceHeight
	return math.clamp(height / h.ReferenceHeight, h.MinScale, 1)
end

-- Calls `apply(scale)` now and whenever the viewport size changes.
function UIStyle.onScreenScale(apply: (number) -> ())
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			apply(UIStyle.screenScale())
		end)
	end
	apply(UIStyle.screenScale())
end

---------------------------------------------------------------------------
-- Buttons and pills
---------------------------------------------------------------------------

-- Face + lip + label inside `holder`. The lip is the same pill shifted down,
-- showing as a darker 3D edge under the face.
local function buildPill(holder: GuiObject, variant: Variant, text: string): (Frame, Frame, Frame, TextLabel)
	local s = style()
	local colors: Types.ButtonColors = s.Buttons[variant]
	local lipPx = s.ButtonLipOffset

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.Parent = holder
	local press = Instance.new("UIScale")
	press.Name = "PressScale"
	press.Parent = content

	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.Position = UDim2.fromOffset(0, lipPx)
	lip.Size = UDim2.new(1, 0, 1, -lipPx)
	lip.BackgroundColor3 = colors.Lip
	lip.BorderSizePixel = 0
	lip.ZIndex = 1
	lip.Parent = content
	corner(lip, s.ButtonCornerRadius)
	border(lip, colors.Border, s.ButtonBorderThickness)

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, -lipPx)
	face.BackgroundColor3 = Color3.new(1, 1, 1) -- tinted by the gradient
	face.BorderSizePixel = 0
	face.ZIndex = 2
	face.Parent = content
	corner(face, s.ButtonCornerRadius)
	verticalGradient(face, colors.Top, colors.Bottom)
	border(face, colors.Border, s.ButtonBorderThickness)

	local label = UIStyle.label(text)
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(s.ButtonLabelFill.X, s.ButtonLabelFill.Y)
	label.ZIndex = 3
	label.Parent = face
	return content, face, lip, label
end

-- Non-interactive pill (key hints, tags): same look as a button.
function UIStyle.pill(variant: Variant, text: string, size: UDim2): Pill
	local root = Instance.new("Frame")
	root.Name = "Pill"
	root.Size = size
	root.BackgroundTransparency = 1
	local content, face, lip, label = buildPill(root, variant, text)
	return { Root = root, Content = content, Face = face, Lip = lip, Label = label }
end

-- Pressable pill button. Shrinks to ButtonPressScale while held (mouse and touch).
function UIStyle.button(variant: Variant, text: string, size: UDim2): Button
	local s = style()
	local button = Instance.new("TextButton")
	button.Size = size
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.Text = ""
	button.Selectable = true
	local content, face, lip, label = buildPill(button, variant, text)

	local press = content:FindFirstChild("PressScale") :: UIScale
	local info = TweenInfo.new(s.ButtonPressSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local held: { [InputObject]: boolean } = {}
	local function refresh()
		local down = next(held) ~= nil
		TweenService:Create(press, info, { Scale = if down then s.ButtonPressScale else 1 }):Play()
	end
	button.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			held[input] = true
			refresh()
		end
	end)
	button.InputEnded:Connect(function(input)
		if held[input] then
			held[input] = nil
			refresh()
		end
	end)
	button.MouseLeave:Connect(function()
		table.clear(held)
		refresh()
	end)
	return { Button = button, Content = content, Face = face, Lip = lip, Label = label }
end

---------------------------------------------------------------------------
-- Progress bars
---------------------------------------------------------------------------

-- Fill colour at `t` (0..1 along the track) from the Bar.FillStops.
function UIStyle.barColor(t: number): Color3
	local stops = style().Bar.FillStops
	if t <= stops[1].At then
		return stops[1].Color
	end
	for i = 2, #stops do
		local a, b = stops[i - 1], stops[i]
		if t <= b.At then
			return a.Color:Lerp(b.Color, (t - a.At) / math.max(b.At - a.At, 1e-6))
		end
	end
	return stops[#stops].Color
end

-- Dark rounded track with a black stroke, gradient fill and white outlined text inside.
-- Vertical bars fill bottom-up and their text reads bottom-to-top.
function UIStyle.bar(text: string, vertical: boolean?): Bar
	local s = style()
	local b = s.Bar
	local isVertical = vertical == true

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = b.TrackColor
	track.BorderSizePixel = 0
	corner(track, b.CornerRadius)
	border(track, s.OutlineColor, b.StrokeThickness)

	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.fromOffset(b.Padding, b.Padding)
	inner.Size = UDim2.new(1, -2 * b.Padding, 1, -2 * b.Padding)
	inner.BackgroundTransparency = 1
	inner.Parent = track

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = if isVertical then Vector2.new(0, 1) else Vector2.zero
	fill.Position = if isVertical then UDim2.fromScale(0, 1) else UDim2.fromScale(0, 0)
	fill.Size = if isVertical then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1) -- tinted by the gradient
	fill.BorderSizePixel = 0
	fill.Parent = inner
	corner(fill, UDim.new(b.CornerRadius.Scale, math.max(b.CornerRadius.Offset - b.Padding, 0)))
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = if isVertical then -90 else 0 -- sequence start at the bottom / left
	gradient.Parent = fill

	local label = UIStyle.label(text)
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.ZIndex = 3
	label.Parent = track
	if isVertical then
		label.Rotation = -90
	end

	local bar: Bar = { Track = track, Fill = fill, Gradient = gradient, Label = label, Vertical = isVertical }
	UIStyle.setBar(bar, 0)
	return bar
end

-- Sets the fill to `value` (0..1). The gradient shows the stops for the part of
-- the track that is filled, so colours stay put as the fill grows. `color`
-- overrides the gradient with one flat colour (e.g. cooldown).
function UIStyle.setBar(bar: Bar, value: number, color: Color3?)
	local v = math.clamp(value, 0, 1)
	bar.Fill.Size = if bar.Vertical then UDim2.fromScale(1, v) else UDim2.fromScale(v, 1)
	bar.Fill.Visible = v > 0
	if color then
		bar.Gradient.Color = ColorSequence.new(color)
		return
	end
	if v <= 1e-3 then
		bar.Gradient.Color = ColorSequence.new(UIStyle.barColor(0))
		return
	end
	local keys = { ColorSequenceKeypoint.new(0, UIStyle.barColor(0)) }
	for _, stop in style().Bar.FillStops do
		if stop.At > 0 and stop.At < v then
			table.insert(keys, ColorSequenceKeypoint.new(stop.At / v, stop.Color))
		end
	end
	table.insert(keys, ColorSequenceKeypoint.new(1, UIStyle.barColor(v)))
	bar.Gradient.Color = ColorSequence.new(keys)
end

---------------------------------------------------------------------------
-- Badges, count pills, pop-ups (first used by the M2/M4 HUD)
---------------------------------------------------------------------------

-- Gradient pill with an icon (emoji / simple shape text for now) overlapping
-- its left edge. Returns the badge frame and its value label.
function UIStyle.badge(icon: string, text: string, size: UDim2, top: Color3?, bottom: Color3?): (Frame, TextLabel)
	local s = style()
	local bs = s.Badge
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.Size = size
	badge.BackgroundColor3 = Color3.new(1, 1, 1)
	badge.BorderSizePixel = 0
	corner(badge, s.ButtonCornerRadius)
	verticalGradient(badge, top or bs.Top, bottom or bs.Bottom)
	border(badge, s.OutlineColor, s.ButtonBorderThickness)

	local iconLabel = UIStyle.label(icon)
	iconLabel.Name = "Icon"
	iconLabel.AnchorPoint = Vector2.new(bs.IconOverlap, 0.5)
	iconLabel.Position = UDim2.fromScale(0, 0.5)
	iconLabel.Size = UDim2.fromScale(bs.IconSize, bs.IconSize)
	iconLabel.SizeConstraint = Enum.SizeConstraint.RelativeYY
	iconLabel.ZIndex = 3
	iconLabel.Parent = badge

	local value = UIStyle.label(text)
	value.Name = "Value"
	value.AnchorPoint = Vector2.new(1, 0.5)
	value.Position = UDim2.new(1, -8, 0.5, 0)
	value.Size = UDim2.new(1 - bs.IconSize * (1 - bs.IconOverlap) * 0.5, -16, 0.8, 0)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.ZIndex = 2
	value.Parent = badge
	return badge, value
end

-- Small dark pill for counts ("x3", "12/15"). Auto-sizes to its text width.
function UIStyle.countPill(text: string, height: number): TextLabel
	local s = style()
	local cp = s.CountPill
	local pill = Instance.new("TextLabel")
	pill.Name = "Count"
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(height, height)
	pill.BackgroundColor3 = cp.Color
	pill.BackgroundTransparency = cp.Transparency
	pill.BorderSizePixel = 0
	pill.Text = text
	pill.TextSize = math.floor(height * 0.75)
	UIStyle.text(pill, { Height = height * 0.75 })
	corner(pill, UDim.new(0.5, 0))
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, cp.PaddingX)
	padding.PaddingRight = UDim.new(0, cp.PaddingX)
	padding.Parent = pill
	return pill
end

-- Coloured outlined text that pops in at `position`, floats up and fades, then
-- destroys itself ("+500", "LARGE!").
function UIStyle.popup(parent: Instance, text: string, color: Color3, position: UDim2, size: UDim2): TextLabel
	local p = style().Popup
	local label = UIStyle.label(text, { Color = color })
	label.Name = "Popup"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = size
	label.ZIndex = 10
	local scale = Instance.new("UIScale")
	scale.Scale = p.PopScale
	scale.Parent = label
	label.Parent = parent
	local outline = label:FindFirstChild("TextOutline") :: UIStroke

	TweenService:Create(scale, TweenInfo.new(p.PopSeconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(
		label,
		TweenInfo.new(p.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = position - UDim2.fromOffset(0, p.RisePixels) }
	):Play()
	local fadeInfo = TweenInfo.new(
		p.Seconds * (1 - p.FadeFrom),
		Enum.EasingStyle.Linear,
		Enum.EasingDirection.In,
		0,
		false,
		p.Seconds * p.FadeFrom
	)
	TweenService:Create(label, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, fadeInfo, { Transparency = 1 }):Play()
	task.delay(p.Seconds, function()
		label:Destroy()
	end)
	return label
end

return UIStyle
