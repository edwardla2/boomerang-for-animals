--!strict
-- Keeps world labels (THROW spot, plot name, pen $/s, rarity tags, zone names
-- on the ground, custom prompts) from overlapping each other or the HUD.
-- Every label is a BillboardGui/SurfaceGui tagged Config.WorldLabels.Tag with
-- a "LabelKind" attribute. Each frame the labels are boxed on screen and taken
-- in priority order: a label whose box hits the HUD or a label already shown
-- is hidden (Enabled = false) until the space is free again. Kinds listed in
-- HideInThrowMode are hidden while the local player is in throw mode.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local C = Config.WorldLabels
local localPlayer = Players.LocalPlayer

local WorldLabels = {}

type Rect = { X0: number, Y0: number, X1: number, Y1: number }

local hudRects: { Rect } = {}
local lastHudRead = -math.huge

local function overlaps(a: Rect, b: Rect): boolean
	return a.X0 < b.X1 and b.X0 < a.X1 and a.Y0 < b.Y1 and b.Y0 < a.Y1
end

local function visibleChain(g: GuiObject, root: Instance): boolean
	local node: Instance? = g
	while node and node ~= root do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return true
end

-- Boxes of the HUD elements that draw something (text, images, filled frames).
local function readHud(cam: Camera)
	hudRects = {}
	local inset = GuiService:GetGuiInset()
	local screen = cam.ViewportSize
	local maxArea = screen.X * screen.Y * C.HudMaxFraction
	for _, name in C.HudGuis do
		local sg = localPlayer.PlayerGui:FindFirstChild(name)
		if not (sg and sg:IsA("ScreenGui") and sg.Enabled) then
			continue
		end
		local offset = if sg.IgnoreGuiInset then Vector2.zero else inset
		for _, g in sg:GetDescendants() do
			if not g:IsA("GuiObject") then
				continue
			end
			local draws = (g:IsA("TextLabel") or g:IsA("TextButton")) and (g :: TextLabel).Text ~= ""
				or g:IsA("ImageLabel")
				or g:IsA("ImageButton")
				or g:IsA("ViewportFrame")
				or g.BackgroundTransparency < 0.9
			local size = g.AbsoluteSize
			if draws and size.X * size.Y > 0 and size.X * size.Y < maxArea and visibleChain(g, sg) then
				local pos = g.AbsolutePosition + offset
				table.insert(hudRects, { X0 = pos.X, Y0 = pos.Y, X1 = pos.X + size.X, Y1 = pos.Y + size.Y })
			end
		end
	end
end

-- Screen box of a BillboardGui (centred on its anchor point).
local function billboardRect(cam: Camera, gui: BillboardGui): Rect?
	local adornee = gui.Adornee or gui.Parent
	local at: Vector3
	if adornee and adornee:IsA("BasePart") then
		at = adornee.Position
	elseif adornee and adornee:IsA("Attachment") then
		at = adornee.WorldPosition
	elseif adornee and adornee:IsA("Model") then
		at = adornee:GetPivot().Position
	else
		return nil
	end
	local cf = cam.CFrame
	local so = gui.StudsOffset
	at += gui.StudsOffsetWorldSpace + cf.RightVector * so.X + cf.UpVector * so.Y - cf.LookVector * so.Z
	local p, onScreen = cam:WorldToViewportPoint(at)
	if not onScreen or p.Z > gui.MaxDistance then
		return nil
	end
	local pxPerStud = cam.ViewportSize.Y / (2 * p.Z * math.tan(math.rad(cam.FieldOfView) / 2))
	local w = gui.Size.X.Offset + gui.Size.X.Scale * pxPerStud
	local h = gui.Size.Y.Offset + gui.Size.Y.Scale * pxPerStud
	local m = C.Margin
	return { X0 = p.X - w / 2 - m, Y0 = p.Y - h / 2 - m, X1 = p.X + w / 2 + m, Y1 = p.Y + h / 2 + m }
end

-- Screen box of a SurfaceGui: the projected corners of its face, shrunk to the
-- share of the canvas its text really covers (a zone name is far narrower
-- than the strip it lies on).
local function surfaceRect(cam: Camera, gui: SurfaceGui): Rect?
	local part = gui.Adornee or gui.Parent
	if not (part and part:IsA("BasePart")) then
		return nil
	end
	local half = part.Size / 2
	local normal = Vector3.FromNormalId(gui.Face)
	local others: { Vector3 } = {}
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		if math.abs(axis:Dot(normal)) < 0.5 then
			table.insert(others, axis)
		end
	end
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			local corner = (normal + others[1] * a + others[2] * b) * half
			local p = cam:WorldToViewportPoint(part.CFrame:PointToWorldSpace(corner))
			if p.Z <= 0 then
				return nil
			end
			x0, y0, x1, y1 = math.min(x0, p.X), math.min(y0, p.Y), math.max(x1, p.X), math.max(y1, p.Y)
		end
	end
	local screen = cam.ViewportSize
	if x1 < 0 or y1 < 0 or x0 > screen.X or y0 > screen.Y then
		return nil
	end
	local text = gui:FindFirstChildWhichIsA("TextLabel", true)
	local canvas = gui.AbsoluteSize
	if text and canvas.X > 0 and canvas.Y > 0 then
		local fx = math.clamp(text.TextBounds.X / canvas.X, 0.05, 1)
		local fy = math.clamp(text.TextBounds.Y / canvas.Y, 0.05, 1)
		local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
		local hw, hh = (x1 - x0) / 2 * fx, (y1 - y0) / 2 * fy
		x0, x1, y0, y1 = cx - hw, cx + hw, cy - hh, cy + hh
	end
	return { X0 = x0, Y0 = y0, X1 = x1, Y1 = y1 }
end

local function update()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	if now - lastHudRead >= C.HudRefreshSeconds then
		lastHudRead = now
		readHud(cam)
	end
	local throwing = localPlayer:GetAttribute("InThrowMode") == true
	local labels: { { Gui: LayerCollector, Priority: number } } = {}
	for _, gui in CollectionService:GetTagged(C.Tag) do
		if gui:IsA("LayerCollector") and gui:IsDescendantOf(game) then
			local kind = gui:GetAttribute("LabelKind")
			local priority = if typeof(kind) == "string" then C.Priorities[kind] or 0 else 0
			if throwing and typeof(kind) == "string" and C.HideInThrowMode[kind] then
				gui.Enabled = false
			else
				table.insert(labels, { Gui = gui, Priority = priority })
			end
		end
	end
	table.sort(labels, function(a, b)
		return a.Priority > b.Priority
	end)
	local taken: { Rect } = table.clone(hudRects)
	for _, l in labels do
		local gui = l.Gui
		local rect = if gui:IsA("BillboardGui")
			then billboardRect(cam, gui)
			elseif gui:IsA("SurfaceGui") then surfaceRect(cam, gui)
			else nil
		if not rect then
			gui.Enabled = true -- off screen or too far: nothing to collide with
			continue
		end
		local clear = true
		for _, r in taken do
			if overlaps(rect, r) then
				clear = false
				break
			end
		end
		gui.Enabled = clear
		if clear then
			table.insert(taken, rect)
		end
	end
end

function WorldLabels.start()
	RunService:BindToRenderStep("WorldLabels", Enum.RenderPriority.Last.Value, update)
end

return WorldLabels
