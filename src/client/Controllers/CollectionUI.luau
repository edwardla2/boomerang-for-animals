--!strict
-- Hotbar (slot 1 boomerang, then carried animals), the "My Animals" panel
-- (blue paw tab on the right edge), banners ("Pen full!", "Welcome back!")
-- and the pen's PLACE prompt (shown on your own tower while carrying).
-- Everything is drawn from the server's Inventory snapshots; buttons only
-- send AnimalAction intents (GDD §8, Snipe frames 21–26).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local AnimalLook = require(ReplicatedStorage.Shared.AnimalLook)
local CatchMath = require(ReplicatedStorage.Shared.CatchMath)
local Icons = require(script.Parent.Parent.UI.Icons)

local CollectionUI = {}

local localPlayer = Players.LocalPlayer
local H = Config.Hotbar
local P = Config.AnimalsPanel
local snapshot: Types.InventorySnapshot =
	{ Animals = {}, PenCapacity = Config.Pen.StartCapacity, NextSlotPrice = nil, Carrying = nil }
local actionRemote: RemoteEvent

local gui: ScreenGui
local hotbar: Frame
local panel: Frame
local panelOpen = false
local list: ScrollingFrame
local tab: TextButton
local hotbarIds: { string } = {}
local knownIds: { [string]: boolean }? = nil -- nil until the first snapshot
local popIds: { [string]: boolean } = {} -- just caught: shown first with a bounce

local function act(action: string, id: string?)
	actionRemote:FireServer(action, id)
end

local function sorted(filter: (Types.OwnedAnimal) -> boolean): { Types.OwnedAnimal }
	local out = {}
	for _, a in snapshot.Animals do
		if filter(a) then
			table.insert(out, a)
		end
	end
	table.sort(out, function(x, y)
		return CatchMath.income(x.Kind, x.Size, x.Mutation) > CatchMath.income(y.Kind, y.Size, y.Mutation)
	end)
	return out
end

-- 3D animal icon in a ViewportFrame.
local function icon(a: Types.OwnedAnimal): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(190, 190, 190)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.8)
	local def = AnimalCatalog.get(a.Kind)
	if def then
		local model = AnimalLook.build(def, "Normal", a.Mutation)
		model:PivotTo(CFrame.Angles(0, math.rad(200), 0))
		model.Parent = vp
		local cam = Instance.new("Camera")
		local r = math.max(def.Size.X, def.Size.Y, def.Size.Z)
		cam.FieldOfView = 40
		cam.CFrame = CFrame.lookAt(Vector3.new(0, r * 0.25, r * 1.7), Vector3.zero)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end
	return vp
end

local function rarityColor(rarity: string): Color3
	return Config.UIStyle.RarityColors[rarity] or Config.Reveal.RarityWordColors[rarity] or Color3.new(1, 1, 1)
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

---------------------------------------------------------------------------
-- Banners
---------------------------------------------------------------------------
local function banner(text: string, color: Color3)
	local n = Config.Notice
	local s = UIStyle.screenScale()
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0.2, 0)
	frame.Size = UDim2.fromOffset(n.Size.X * s, n.Size.Y * s)
	frame.BackgroundColor3 = color
	frame.ZIndex = 30
	corner(frame, UDim.new(0, 10))
	stroke(frame, Color3.new(0, 0, 0), 3)
	local label = UIStyle.label(text)
	label.Size = UDim2.fromScale(0.92, 0.7)
	label.Position = UDim2.fromScale(0.04, 0.15)
	label.ZIndex = 31
	label.Parent = frame
	frame.Parent = gui
	local sc = Instance.new("UIScale")
	sc.Scale = 1.3
	sc.Parent = frame
	TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(n.Seconds, function()
		frame:Destroy()
	end)
end

local function onNotice(kind: string, amount: number?)
	local n = Config.Notice
	if kind == "PenFull" then
		banner(Config.Pen.PenFullText, n.Color)
	elseif kind == "WelcomeBack" then
		banner("Welcome back! +$" .. CatchMath.short(amount or 0), n.WelcomeColor)
	elseif kind == "Sold" then
		banner("Sold! +$" .. CatchMath.short(amount or 0), n.WelcomeColor)
	elseif kind == "NotEnoughCash" then
		banner("Need $" .. CatchMath.short(amount or 0), n.Color)
	elseif kind == "Bought" then
		banner("Pen now holds " .. tostring(amount), n.WelcomeColor)
	end
end

---------------------------------------------------------------------------
-- Hotbar
---------------------------------------------------------------------------
local function slotFrame(index: number, selected: boolean): TextButton
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = false
	b.Size = UDim2.fromOffset(H.SlotSize, H.SlotSize)
	b.LayoutOrder = index
	b.BackgroundColor3 = H.SlotColor
	b.BackgroundTransparency = 0.15
	corner(b, UDim.new(0, 8))
	stroke(b, if selected then H.SelectedColor else Color3.new(0, 0, 0), if selected then 3 else 2)
	local num = UIStyle.label(tostring(index))
	num.Size = UDim2.fromOffset(16, 16)
	num.Position = UDim2.fromOffset(4, 2)
	num.TextXAlignment = Enum.TextXAlignment.Left
	num.ZIndex = 3
	num.Parent = b
	b.Parent = hotbar
	return b
end

local function rebuildHotbar()
	for _, c in hotbar:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local boomerangSlot = slotFrame(1, snapshot.Carrying == nil)
	local bi = Icons.make("Boomerang", 2)
	bi.AnchorPoint = Vector2.new(0.5, 0.5)
	bi.Position = UDim2.fromScale(0.5, 0.55)
	bi.Size = UDim2.fromScale(0.7, 0.7)
	bi.Parent = boomerangSlot
	boomerangSlot.Activated:Connect(function()
		act("Uncarry")
	end)
	-- Carried first, then the best of the backpack.
	local backpack = sorted(function(a)
		return a.Slot == 0
	end)
	table.sort(backpack, function(x, y)
		if (x.Id == snapshot.Carrying) ~= (y.Id == snapshot.Carrying) then
			return x.Id == snapshot.Carrying
		end
		if (popIds[x.Id] == true) ~= (popIds[y.Id] == true) then
			return popIds[x.Id] == true
		end
		return CatchMath.income(x.Kind, x.Size, x.Mutation) > CatchMath.income(y.Kind, y.Size, y.Mutation)
	end)
	hotbarIds = {}
	for i = 1, math.min(H.AnimalSlots, #backpack) do
		local a = backpack[i]
		hotbarIds[i] = a.Id
		local b = slotFrame(i + 1, a.Id == snapshot.Carrying)
		local vp = icon(a)
		vp.Size = UDim2.fromScale(0.9, 0.9)
		vp.Position = UDim2.fromScale(0.05, 0.02)
		vp.Parent = b
		local price = UIStyle.label(
			"$" .. CatchMath.short(CatchMath.income(a.Kind, a.Size, a.Mutation)) .. "/s",
			{ Color = Config.Reveal.IncomeColor }
		)
		price.Size = UDim2.new(1, -4, 0.3, 0)
		price.Position = UDim2.new(0, 2, 0.7, 0)
		price.ZIndex = 3
		price.Parent = b
		b.Activated:Connect(function()
			act(if a.Id == snapshot.Carrying then "Uncarry" else "Carry", a.Id)
		end)
		if popIds[a.Id] then
			-- Just caught: the slot bounces in and its outline flashes.
			local ret = Config.Return
			local scale = Instance.new("UIScale")
			scale.Scale = ret.HotbarPopFrom
			scale.Parent = b
			TweenService:Create(
				scale,
				TweenInfo.new(ret.HotbarPopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
			local outline = b:FindFirstChildWhichIsA("UIStroke")
			if outline then
				local normal = outline.Color
				outline.Color = ret.HotbarFlashColor
				TweenService:Create(outline, TweenInfo.new(ret.HotbarPopSeconds * 2), { Color = normal }):Play()
			end
		end
	end
	popIds = {}
end

---------------------------------------------------------------------------
-- My Animals panel
---------------------------------------------------------------------------
local function smallButton(variant: string, text: string, parent: Instance, y: number, onClick: () -> ())
	local b = UIStyle.button(variant, text, UDim2.new(0.3, 0, 0.36, 0))
	b.Button.AnchorPoint = Vector2.new(1, 0)
	b.Button.Position = UDim2.new(1, -8, y, 0)
	b.Button.ZIndex = 4
	b.Button.Parent = parent
	b.Button.Activated:Connect(onClick)
end

local function card(a: Types.OwnedAnimal, order: number, onPlot: boolean)
	local def = AnimalCatalog.get(a.Kind)
	if not def then
		return
	end
	local c = Instance.new("Frame")
	c.Size = UDim2.new(1, -12, 0, P.CardHeight * UIStyle.screenScale())
	c.LayoutOrder = order
	c.BackgroundColor3 = P.CardColor
	corner(c, UDim.new(0, 10))
	stroke(c, Color3.fromRGB(230, 230, 240), 2)
	local square = Instance.new("Frame")
	square.Size = UDim2.new(0, 0, 0.82, 0)
	square.SizeConstraint = Enum.SizeConstraint.RelativeYY
	square.Position = UDim2.new(0, 8, 0.09, 0)
	square.BackgroundColor3 = rarityColor(def.Rarity)
	corner(square, UDim.new(0, 8))
	square.Parent = c
	square.Size = UDim2.new(0.82, 0, 0.82, 0)
	local vp = icon(a)
	vp.Parent = square
	local x = 0.3
	local mutation = Config.Mutations[a.Mutation]
	if mutation and mutation.Word ~= "" then
		local m = UIStyle.label(mutation.Word, { Color = mutation.Color })
		m.Size = UDim2.new(0.38, 0, 0.17, 0)
		m.Position = UDim2.new(x, 0, 0.04, 0)
		m.TextXAlignment = Enum.TextXAlignment.Left
		m.Parent = c
	end
	local name = UIStyle.label(def.DisplayName, { Color = rarityColor(def.Rarity) })
	name.Size = UDim2.new(0.4, 0, 0.27, 0)
	name.Position = UDim2.new(x, 0, 0.2, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Parent = c
	local size = Config.Sizes[a.Size]
	local sz = UIStyle.label(if size.Word ~= "" then size.Word else "NORMAL")
	sz.Size = UDim2.new(0.3, 0, 0.17, 0)
	sz.Position = UDim2.new(x, 0, 0.5, 0)
	sz.TextXAlignment = Enum.TextXAlignment.Left
	sz.Parent = c
	local inc = UIStyle.label(
		"$" .. CatchMath.short(CatchMath.income(a.Kind, a.Size, a.Mutation)) .. "/s",
		{ Color = Config.Reveal.IncomeColor }
	)
	inc.Size = UDim2.new(0.36, 0, 0.22, 0)
	inc.Position = UDim2.new(x, 0, 0.7, 0)
	inc.TextXAlignment = Enum.TextXAlignment.Left
	inc.Parent = c
	if onPlot then
		smallButton("Secondary", "PICK UP", c, 0.08, function()
			act("PickUp", a.Id)
		end)
	else
		smallButton("Quests", "EQUIP", c, 0.08, function()
			act("Equip", a.Id)
		end)
	end
	smallButton("Primary", "SELL", c, 0.54, function()
		act("Sell", a.Id)
	end)
	c.Parent = list
end

local function header(text: string, order: number)
	local h = UIStyle.label(text)
	h.Size = UDim2.new(1, -16, 0, 30 * UIStyle.screenScale())
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.LayoutOrder = order
	h.Parent = list
end

local function rebuildPanel()
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local placed = sorted(function(a)
		return a.Slot > 0
	end)
	local backpack = sorted(function(a)
		return a.Slot == 0
	end)
	local order = 1
	header(string.format("ON YOUR PLOT %d/%d", #placed, snapshot.PenCapacity), order)
	for _, a in placed do
		order += 1
		card(a, order, true)
	end
	order += 1
	header(string.format("BACKPACK %d", #backpack), order)
	for _, a in backpack do
		order += 1
		card(a, order, false)
	end
end

local function panelWidth(): number
	local cam = Workspace.CurrentCamera
	local w = cam and cam.ViewportSize.X or 800
	local scale = if UserInputService.TouchEnabled then P.PhoneWidthScale else P.WidthScale
	return math.clamp(w * scale, P.MinWidth * UIStyle.screenScale(), P.MaxWidth)
end

local function setPanelOpen(open: boolean)
	panelOpen = open
	local w = panelWidth()
	panel.Size = UDim2.new(0, w, 0.86, 0)
	local info = TweenInfo.new(P.SlideSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService
		:Create(panel, info, { Position = if open then UDim2.new(1, -8, 0.07, 0) else UDim2.new(1, w + 40, 0.07, 0) })
		:Play()
	tab.Visible = not open
	-- The panel covers the top-right Lucky Throw badge; hide it rather than clip it.
	local hud = localPlayer.PlayerGui:FindFirstChild("Hud")
	local lucky = hud and hud:FindFirstChild("LuckyThrow", true)
	if lucky and lucky:IsA("GuiObject") then
		lucky.Visible = not open
	end
	if open then
		rebuildPanel()
	end
end

local function buildPanel()
	panel = Instance.new("Frame")
	panel.Name = "MyAnimals"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, 600, 0.07, 0)
	panel.BackgroundColor3 = P.BodyColor
	panel.ZIndex = 2
	corner(panel, UDim.new(0, 14))
	stroke(panel, Color3.new(0, 0, 0), 4)
	panel.Parent = gui

	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, 0, 0.11, 0)
	head.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(head, UDim.new(0, 14))
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(P.HeaderColor, P.HeaderColor2)
	g.Rotation = 90
	g.Parent = head
	head.Parent = panel
	local title = UIStyle.label("My Animals")
	title.Size = UDim2.new(0.8, 0, 0.75, 0)
	title.Position = UDim2.new(0.05, 0, 0.12, 0)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = head

	list = Instance.new("ScrollingFrame")
	list.Position = UDim2.new(0, 6, 0.12, 0)
	list.Size = UDim2.new(1, -12, 0.74, 0)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = list

	local best = UIStyle.button("Quests", "EQUIP BEST", UDim2.new(0.94, 0, 0.11, 0))
	best.Button.AnchorPoint = Vector2.new(0.5, 1)
	best.Button.Position = UDim2.new(0.5, 0, 1, -6)
	best.Button.Parent = panel
	best.Button.Activated:Connect(function()
		act("EquipBest")
	end)

	-- Close tab on the panel's left edge.
	local close = UIStyle.button("Primary", ">", UDim2.fromOffset(44, 44))
	close.Button.AnchorPoint = Vector2.new(1, 0.5)
	close.Button.Position = UDim2.new(0, 4, 0.5, 0)
	close.Button.Parent = panel
	close.Button.Activated:Connect(function()
		setPanelOpen(false)
	end)

	-- Blue paw tab on the right edge opens it.
	tab = Instance.new("TextButton")
	tab.Name = "AnimalsTab"
	tab.AnchorPoint = Vector2.new(1, 0.5)
	tab.Position = UDim2.new(1, 0, 0.5, 0)
	tab.Size = UDim2.fromOffset(58, 64)
	tab.BackgroundColor3 = P.TabColor
	tab.Text = "🐾"
	tab.TextScaled = true
	tab.Parent = gui
	corner(tab, UDim.new(0, 12))
	stroke(tab, Color3.new(0, 0, 0), 3)
	tab.Activated:Connect(function()
		setPanelOpen(true)
	end)
end

---------------------------------------------------------------------------
-- Pen PLACE prompt: only on your own tower, only while carrying.
---------------------------------------------------------------------------
local function updatePrompts()
	local index = localPlayer:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("World") and (Workspace :: any).World:FindFirstChild("Plots")
	if not plots then
		return
	end
	for _, plot in plots:GetChildren() do
		local tower = plot:FindFirstChild("PenTower")
		local anchor = tower and tower:FindFirstChild("PlaceAnchor")
		local prompt = anchor and anchor:FindFirstChild("Place")
		if prompt and prompt:IsA("ProximityPrompt") then
			local mine = plot.Name == "Plot" .. tostring(index)
			prompt.Enabled = mine and snapshot.Carrying ~= nil
			local carried = snapshot.Carrying
			for _, a in snapshot.Animals do
				if a.Id == carried then
					local def = AnimalCatalog.get(a.Kind)
					prompt.ObjectText = def and def.DisplayName or ""
				end
			end
		end
		local signBoard = tower and tower:FindFirstChild("SignBoard")
		local buy = signBoard and signBoard:FindFirstChild("BuyCube")
		if buy and buy:IsA("ProximityPrompt") then
			buy.Enabled = plot.Name == "Plot" .. tostring(index) and snapshot.NextSlotPrice ~= nil
		end
	end
end

local function onInventory(snap: Types.InventorySnapshot)
	snapshot = snap
	-- Animals that weren't there before (and are in the backpack) just landed.
	local known = knownIds
	local now: { [string]: boolean } = {}
	for _, a in snap.Animals do
		now[a.Id] = true
		if known and not known[a.Id] and a.Slot == 0 then
			popIds[a.Id] = true
		end
	end
	knownIds = now
	rebuildHotbar()
	if panelOpen then
		rebuildPanel()
	end
	updatePrompts()
end

function CollectionUI.start()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	actionRemote = Remotes.event("AnimalAction")
	gui = Instance.new("ScreenGui")
	gui.Name = "Collection"
	gui.ResetOnSpawn = false
	-- Children draw over their parents (the panel's cards sit on a ZIndex-2 panel).
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	hotbar = Instance.new("Frame")
	hotbar.Name = "Hotbar"
	hotbar.AnchorPoint = Vector2.new(0.5, 1)
	hotbar.Position = UDim2.new(0.5, 0, 1, -H.BottomMargin)
	hotbar.Size = UDim2.fromOffset((H.SlotSize + H.SlotGap) * (H.AnimalSlots + 1), H.SlotSize)
	hotbar.BackgroundTransparency = 1
	hotbar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, H.SlotGap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = hotbar
	local hs = Instance.new("UIScale")
	hs.Parent = hotbar
	UIStyle.onScreenScale(function(s)
		hs.Scale = s
	end)

	buildPanel()
	rebuildHotbar()
	Remotes.event("Inventory").OnClientEvent:Connect(onInventory)
	Remotes.event("Notice").OnClientEvent:Connect(onNotice)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local slot = table.find(H.Keys, input.KeyCode)
		if slot == 1 then
			act("Uncarry")
		elseif slot then
			local id = hotbarIds[slot - 1]
			if id then
				act(if id == snapshot.Carrying then "Uncarry" else "Carry", id)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			updatePrompts()
		end
	end)
end

-- Hide the panel / tab in throw mode so they don't cover the field.
function CollectionUI.setThrowMode(active: boolean)
	if active and panelOpen then
		setPanelOpen(false)
	end
	tab.Visible = not active and not panelOpen
end

return CollectionUI
