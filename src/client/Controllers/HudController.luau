--!strict
-- Snipe-style HUD (SCOPE §10), pulled into M1. Values that don't exist yet are
-- placeholders from Config.Hud; their buttons pop "Coming soon!".
--   top-centre   "RANGE: <value>" + "NEXT: <zone> <range> / <required>" bar
--   bottom-left  cash and $/s badges with drawn icons
--   left side    big Shop / Index / Quests buttons (slide off in throw mode;
--                the timing meter takes that side)
--   top-right    Lucky Throw badge with a real throw counter (server attribute)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)
local Icons = require(script.Parent.Parent.UI.Icons)
local ThrowModeController = require(script.Parent.ThrowModeController)

local HudController = {}

local localPlayer = Players.LocalPlayer

local MENU_ICONS: { [string]: Icons.Kind } = {
	Shop = "Cart",
	Index = "Book",
	Quests = "Clipboard",
}

local gui: ScreenGui
local menu: Frame
local menuHidden = false
local scales: { UIScale } = {} -- one per HUD group; all follow hudScale()

-- Small screens shrink the whole HUD (UIStyle.screenScale).
local function hudScale(): number
	return UIStyle.screenScale()
end

-- Adds a UIScale to a HUD group (it scales about the group's AnchorPoint).
local function scaled(group: GuiObject)
	local s = Instance.new("UIScale")
	s.Scale = hudScale()
	s.Parent = group
	table.insert(scales, s)
end

local function refreshScale()
	local value = hudScale()
	for _, s in scales do
		s.Scale = value
	end
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function comingSoon(near: GuiObject)
	local h = Config.Hud
	local pos = near.AbsolutePosition + near.AbsoluteSize / 2
	-- Pop beside the element, kept on screen.
	local screen = gui.AbsoluteSize
	local x = math.clamp(pos.X, h.ComingSoonSize.X / 2 + 8, screen.X - h.ComingSoonSize.X / 2 - 8)
	if near.AbsolutePosition.X < screen.X * 0.3 then
		x = near.AbsolutePosition.X + near.AbsoluteSize.X + h.ComingSoonSize.X / 2 + 10
	end
	UIStyle.popup(
		gui,
		h.ComingSoonText,
		h.ComingSoonColor,
		UDim2.fromOffset(x, pos.Y),
		UDim2.fromOffset(h.ComingSoonSize.X, h.ComingSoonSize.Y)
	)
end

-- Badge with a drawn icon in place of its text icon.
local function iconBadge(kind: Icons.Kind, text: string, size: Vector2, top: Color3, bottom: Color3): (Frame, TextLabel)
	local badge, value = UIStyle.badge("", text, UDim2.fromOffset(size.X, size.Y), top, bottom)
	local iconSlot = badge:FindFirstChild("Icon") :: TextLabel
	local icon = Icons.make(kind, iconSlot.ZIndex)
	icon.Parent = iconSlot
	return badge, value
end

---------------------------------------------------------------------------
-- Top-centre: RANGE + NEXT bar
---------------------------------------------------------------------------
local rangeLabel: TextLabel
local nextBar: UIStyle.Bar

local function setRange(range: number)
	local h = Config.Hud
	rangeLabel.Text = UIStyle.labelValue("RANGE", commas(range), h.RangeValueColor)
	local nextZone = nil
	for _, zone in Config.Zones do
		if zone.RangeRequired > range then
			nextZone = zone
			break
		end
	end
	if nextZone then
		nextBar.Label.Text = string.format(
			"NEXT: %s  %s / %s",
			string.upper(nextZone.DisplayName),
			commas(range),
			commas(nextZone.RangeRequired)
		)
		UIStyle.setBar(nextBar, range / nextZone.RangeRequired)
	else
		nextBar.Label.Text = "ALL ZONES OPEN"
		UIStyle.setBar(nextBar, 1)
	end
end

local function buildRange()
	local h = Config.Hud
	local holder = Instance.new("Frame")
	holder.Name = "Range"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, h.Margin)
	holder.Size = UDim2.fromOffset(h.RangeBarSize.X, h.RangeTextHeight + h.RangeBarGap + h.RangeBarSize.Y)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	scaled(holder)

	rangeLabel = UIStyle.label("")
	rangeLabel.Name = "RangeText"
	rangeLabel.RichText = true
	rangeLabel.Size = UDim2.new(1, 0, 0, h.RangeTextHeight)
	rangeLabel.Parent = holder

	nextBar = UIStyle.bar("")
	local track = nextBar.Track
	track.Name = "NextBar"
	track.Position = UDim2.fromOffset(0, h.RangeTextHeight + h.RangeBarGap)
	track.Size = UDim2.fromOffset(h.RangeBarSize.X, h.RangeBarSize.Y)
	track.Parent = holder
	nextBar.Label.Size = UDim2.fromScale(0.92, 0.72)
	setRange(h.RangePlaceholder)
end

---------------------------------------------------------------------------
-- Bottom-left: cash and $/s
---------------------------------------------------------------------------
-- On touch devices the badges sit above the thumbstick, right of the menu
-- column; otherwise in the bottom-left corner.
local function buildMoney()
	local h = Config.Hud
	local size = h.MoneyBadgeSize
	local hang = size.Y * Config.UIStyle.Badge.IconSize * Config.UIStyle.Badge.IconOverlap

	local holder = Instance.new("Frame")
	holder.Name = "Money"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0, 1)
	holder.Size = UDim2.fromOffset(hang + size.X, size.Y * 2 + h.MoneyBadgeGap)
	holder.Position = if UserInputService.TouchEnabled
		then UDim2.new(0, h.TouchMoneyLeft, 1 - h.TouchMoneyBottomScale, 0)
		else UDim2.new(0, h.Margin, 1 - h.MoneyBottomScale, 0)
	holder.Parent = gui
	scaled(holder)

	local cash, cashValue = iconBadge("Coin", "", size, h.CashBadgeTop, h.CashBadgeBottom)
	cash.Name = "Cash"
	cash.Position = UDim2.fromOffset(hang, 0)
	cash.Parent = holder
	cashValue.Text = "$" .. commas(h.CashPlaceholder)

	local income, incomeValue = iconBadge("Income", "", size, h.IncomeBadgeTop, h.IncomeBadgeBottom)
	income.Name = "Income"
	income.Position = UDim2.fromOffset(hang, size.Y + h.MoneyBadgeGap)
	income.Parent = holder
	incomeValue.Text = "$" .. commas(h.IncomePlaceholder) .. "/s"
	-- Live cash and $/s from the server's player attributes (M2).
	local CatchMath = require(ReplicatedStorage.Shared.CatchMath)
	local function money()
		local cash = localPlayer:GetAttribute("Cash")
		local income = localPlayer:GetAttribute("Income")
		cashValue.Text = "$" .. CatchMath.short(if typeof(cash) == "number" then cash else 0)
		incomeValue.Text = "$" .. CatchMath.short(if typeof(income) == "number" then income else 0) .. "/s"
	end
	localPlayer:GetAttributeChangedSignal("Cash"):Connect(money)
	localPlayer:GetAttributeChangedSignal("Income"):Connect(money)
	task.defer(money)
end

---------------------------------------------------------------------------
-- Left: Shop / Index / Quests
---------------------------------------------------------------------------
local function menuShownPosition(): UDim2
	local h = Config.Hud
	return UDim2.new(0, h.Margin, h.MenuCenterScale, 0)
end

local function menuHiddenPosition(): UDim2
	local h = Config.Hud
	return UDim2.new(0, -(h.MenuButtonSize + h.Margin + 20), h.MenuCenterScale, 0)
end

local function buildMenu()
	local h = Config.Hud
	local count = #h.MenuButtons
	menu = Instance.new("Frame")
	menu.Name = "Menu"
	menu.AnchorPoint = Vector2.new(0, 0.5)
	menu.Position = menuShownPosition()
	menu.Size = UDim2.fromOffset(h.MenuButtonSize, count * h.MenuButtonSize + (count - 1) * h.MenuButtonGap)
	menu.BackgroundTransparency = 1
	menu.Parent = gui
	scaled(menu)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.Padding = UDim.new(0, h.MenuButtonGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = menu

	for i, name in h.MenuButtons do
		local b = UIStyle.button(name, string.upper(name), UDim2.fromOffset(h.MenuButtonSize, h.MenuButtonSize))
		b.Button.Name = name .. "Button"
		b.Button.LayoutOrder = i
		for _, frame in { b.Face, b.Lip } do
			local c = frame:FindFirstChildOfClass("UICorner")
			if c then
				c.CornerRadius = h.MenuCornerRadius
			end
		end
		local kind = MENU_ICONS[name]
		if kind then
			local icon = Icons.make(kind, 3)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.42)
			icon.Size = UDim2.fromScale(h.MenuIconFill, h.MenuIconFill)
			icon.Parent = b.Face
		end
		-- Label overlaps the bottom edge, like Snipe's big menu buttons.
		local label = b.Label
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0.5, 0, 1, -2)
		label.Size = UDim2.new(1.15, 0, 0, h.MenuLabelHeight)
		label.ZIndex = 6
		b.Button.Activated:Connect(function()
			comingSoon(b.Button)
		end)
		b.Button.Parent = menu
	end
end

local function setMenuHidden(hidden: boolean)
	if hidden == menuHidden then
		return
	end
	menuHidden = hidden
	local info = TweenInfo.new(
		Config.Hud.MenuSlideSeconds,
		if hidden then Enum.EasingStyle.Back else Enum.EasingStyle.Quad,
		if hidden then Enum.EasingDirection.In else Enum.EasingDirection.Out
	)
	TweenService:Create(menu, info, { Position = if hidden then menuHiddenPosition() else menuShownPosition() }):Play()
end

---------------------------------------------------------------------------
-- Top-right: Lucky Throw
---------------------------------------------------------------------------
local luckyCount: TextLabel

local function refreshLucky()
	local every = Config.LuckyThrow.Every
	local progress = localPlayer:GetAttribute(Config.LuckyThrow.Attribute)
	local n = if typeof(progress) == "number" then progress else 0
	luckyCount.Text = string.format("%d/%d", n, every)
end

local function buildLucky()
	local h = Config.Hud
	local badge, value = iconBadge("Clover", h.LuckyText, h.LuckyBadgeSize, h.LuckyBadgeTop, h.LuckyBadgeBottom)
	badge.Name = "LuckyThrow"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, -h.Margin, 0, h.Margin)
	badge.Parent = gui
	scaled(badge)
	value.Size = UDim2.new(value.Size.X.Scale, value.Size.X.Offset, 0.62, 0)

	luckyCount = UIStyle.countPill("", h.LuckyCountHeight)
	luckyCount.AnchorPoint = Vector2.new(1, 0.5)
	luckyCount.Position = UDim2.new(1, 4, 1, 2)
	luckyCount.ZIndex = 4
	luckyCount.Parent = badge

	-- The badge is tappable (the Lucky Throw product arrives later).
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 5
	hit.Parent = badge
	hit.Activated:Connect(function()
		comingSoon(badge)
	end)

	localPlayer:GetAttributeChangedSignal(Config.LuckyThrow.Attribute):Connect(refreshLucky)
	refreshLucky()
end

function HudController.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- keep clear of the Roblox top bar
	gui.DisplayOrder = 2
	buildRange()
	buildMoney()
	buildMenu()
	buildLucky()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	UIStyle.onScreenScale(function()
		refreshScale()
	end)

	RunService.RenderStepped:Connect(function()
		setMenuHidden(ThrowModeController.isActive())
	end)
end

return HudController
