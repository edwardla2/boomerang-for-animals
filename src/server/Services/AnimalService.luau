--!strict
-- Owned animals, the pen tower, carrying, cash and income (GDD §8, §9).
-- Server-authoritative: clients only send AnimalAction intents. Data lives in
-- DataService; cash and $/s are mirrored to the "Cash" / "Income" player
-- attributes, the collection to the owner via the Inventory remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local AnimalLook = require(ReplicatedStorage.Shared.AnimalLook)
local CatchMath = require(ReplicatedStorage.Shared.CatchMath)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local PenTower = require(script.Parent.Parent.World.PenTower)

local AnimalService = {}

local towers: { [number]: PenTower.Tower } = {}
local carrying: { [Player]: string } = {}
local carriedModels: { [Player]: Model } = {}
local inventoryRemote: RemoteEvent
local noticeRemote: RemoteEvent

local function notice(player: Player, kind: string, amount: number?)
	noticeRemote:FireClient(player, kind, amount)
end

local function incomeOf(data: DataService.PlayerData): number
	local total = 0
	for _, a in data.Animals do
		if a.Slot > 0 then
			total += CatchMath.income(a.Kind, a.Size, a.Mutation)
		end
	end
	return total
end

local function towerFor(player: Player): PenTower.Tower?
	local index = PlotService.getPlotIndex(player)
	return if index then towers[index] else nil
end

local function freeSlot(data: DataService.PlayerData): number?
	local used = {}
	for _, a in data.Animals do
		used[a.Slot] = true
	end
	for slot = 1, data.PenCapacity do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

local function updateCarriedModel(player: Player, data: DataService.PlayerData)
	local old = carriedModels[player]
	if old then
		old:Destroy()
		carriedModels[player] = nil
	end
	local id = carrying[player]
	local a = id and data.Animals[id]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (a and root and root:IsA("BasePart")) then
		return
	end
	local def = AnimalCatalog.get(a.Kind)
	if not def then
		return
	end
	local model = AnimalLook.build(def, a.Size, a.Mutation)
	-- Carried animals are shown at a fixed, armful size.
	local ext = AnimalLook.extents(def, a.Size)
	model:ScaleTo(model:GetScale() * math.min(1, 2.6 / math.max(ext.X, ext.Y, ext.Z)))
	model.Name = "CarriedAnimal"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
		end
	end
	local primary = model.PrimaryPart :: BasePart
	model:PivotTo(root.CFrame * Config.Hotbar.CarryOffset)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = primary
	weld.Parent = primary
	model.Parent = character
	carriedModels[player] = model
end

local function refresh(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if carrying[player] and not data.Animals[carrying[player]] then
		carrying[player] = nil
	end
	local list: { Types.OwnedAnimal } = {}
	local placed: { PenTower.Placed } = {}
	for id, a in data.Animals do
		table.insert(list, { Id = id, Kind = a.Kind, Size = a.Size, Mutation = a.Mutation, Slot = a.Slot })
		if a.Slot > 0 then
			table.insert(placed, a)
		end
	end
	player:SetAttribute("Cash", data.Cash)
	player:SetAttribute("Income", incomeOf(data))
	local tower = towerFor(player)
	if tower then
		if tower.Capacity ~= data.PenCapacity then
			PenTower.setCapacity(tower, data.PenCapacity)
		end
		PenTower.setAnimals(tower, placed)
	end
	updateCarriedModel(player, data)
	local snapshot: Types.InventorySnapshot = {
		Animals = list,
		PenCapacity = data.PenCapacity,
		NextSlotPrice = CatchMath.nextSlotPrice(data.PenCapacity),
		Carrying = carrying[player],
	}
	inventoryRemote:FireClient(player, snapshot)
end

-- Adds a caught animal to the backpack (sold at once if the backpack is full).
function AnimalService.addAnimal(player: Player, kind: string, size: string, mutation: string)
	local data = DataService.get(player)
	if not data then
		return
	end
	data.TotalCatches += 1
	local backpack = 0
	for _, a in data.Animals do
		if a.Slot == 0 then
			backpack += 1
		end
	end
	if backpack >= Config.Economy.BackpackMax then
		local value = CatchMath.sellValue(kind, size, mutation)
		data.Cash += value
		notice(player, "Sold", value)
	else
		local id = "a" .. data.NextId
		data.NextId += 1
		data.Animals[id] = { Kind = kind, Size = size, Mutation = mutation, Slot = 0 }
		-- A fresh catch goes straight into your hands (hotbar), like Snipe.
		carrying[player] = id
	end
	refresh(player)
end

local actions: { [string]: (Player, DataService.PlayerData, string?) -> () } = {}

function actions.Carry(player, data, id)
	if id and data.Animals[id] and data.Animals[id].Slot == 0 then
		carrying[player] = id
	end
end

function actions.Uncarry(player)
	carrying[player] = nil
end

-- Backpack -> first free cube (Place uses the carried one; Equip names one).
local function place(player: Player, data: DataService.PlayerData, id: string?)
	local a = id and data.Animals[id]
	if not a or a.Slot ~= 0 then
		return
	end
	local slot = freeSlot(data)
	if not slot then
		notice(player, "PenFull")
		return
	end
	a.Slot = slot
	if carrying[player] == id then
		carrying[player] = nil
	end
end

function actions.Place(player, data)
	place(player, data, carrying[player])
end

function actions.Equip(player, data, id)
	place(player, data, id)
end

function actions.PickUp(player, data, id)
	local a = id and data.Animals[id]
	if a and a.Slot > 0 then
		a.Slot = 0
		carrying[player] = id
	end
end

function actions.Sell(player, data, id)
	local a = id and data.Animals[id]
	if not (a and id) then
		return
	end
	local value = CatchMath.sellValue(a.Kind, a.Size, a.Mutation)
	data.Animals[id] = nil
	data.Cash += value
	notice(player, "Sold", value)
end

function actions.EquipBest(player, data)
	local ids = {}
	for id in data.Animals do
		table.insert(ids, id)
	end
	local function value(id: string): number
		local a = data.Animals[id]
		return CatchMath.income(a.Kind, a.Size, a.Mutation)
	end
	table.sort(ids, function(x, y)
		return value(x) > value(y)
	end)
	for i, id in ids do
		data.Animals[id].Slot = if i <= data.PenCapacity then i else 0
	end
	if carrying[player] and data.Animals[carrying[player]].Slot > 0 then
		carrying[player] = nil
	end
end

function actions.BuySlot(player, data)
	local price = CatchMath.nextSlotPrice(data.PenCapacity)
	if not price then
		return
	end
	if data.Cash < price then
		notice(player, "NotEnoughCash", price)
		return
	end
	data.Cash -= price
	data.PenCapacity += 1
	notice(player, "Bought", data.PenCapacity)
end

local function onAction(player: Player, action: any, id: any)
	if typeof(action) ~= "string" or (id ~= nil and typeof(id) ~= "string") then
		return
	end
	local handler = actions[action]
	local data = DataService.get(player)
	if not handler or not data then
		return
	end
	handler(player, data, id)
	refresh(player)
end

local function onLoaded(player: Player, data: DataService.PlayerData)
	-- Offline earnings (GDD §9).
	if data.LastOnline > 0 then
		local eco = Config.Economy
		local away = math.min(os.time() - data.LastOnline, eco.OfflineCapSeconds)
		if away >= eco.OfflineMinSeconds then
			local earned = math.floor(incomeOf(data) * eco.OfflineRate * away)
			if earned > 0 then
				data.Cash += earned
				task.delay(3, notice, player, "WelcomeBack", earned)
			end
		end
	end
	-- Saved slots beyond the capacity go back to the backpack.
	for _, a in data.Animals do
		if a.Slot > data.PenCapacity then
			a.Slot = 0
		end
	end
	refresh(player)
end

function AnimalService.refresh(player: Player)
	refresh(player)
end

function AnimalService.init()
	inventoryRemote = Remotes.event("Inventory")
	noticeRemote = Remotes.event("Notice")
end

function AnimalService.start()
	-- Studio-only test hook (the command bar gets fresh module copies).
	if game:GetService("RunService"):IsStudio() and Config.Debug.StudioHooks then
		local g = _G :: any
		g.AnimalService = AnimalService
		g.AnimalAction = onAction
	end
	for index = 1, Config.World.PlotCount do
		local plot = PlotService.getPlotParts(index)
		if plot then
			local floor = plot.PenFloor
			local top = floor.Position + Vector3.new(0, floor.Size.Y / 2, 0)
			local tower = PenTower.build(top, Config.Pen.StartCapacity, plot.Model)
			towers[index] = tower
			tower.PlacePrompt.Triggered:Connect(function(player)
				if PlotService.getPlotIndex(player) == index then
					onAction(player, "Place", nil)
				end
			end)
			tower.BuyPrompt.Triggered:Connect(function(player)
				if PlotService.getPlotIndex(player) == index then
					onAction(player, "BuySlot", nil)
				end
			end)
		end
	end
	PlotService.onReleased(function(_, index)
		local tower = towers[index]
		if tower then
			PenTower.setAnimals(tower, {})
			PenTower.setCapacity(tower, Config.Pen.StartCapacity)
		end
	end)
	Remotes.event("AnimalAction").OnServerEvent:Connect(onAction)
	DataService.onLoaded(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		carrying[player] = nil
		carriedModels[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			refresh(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			refresh(player)
		end)
	end
	-- Income tick.
	task.spawn(function()
		while true do
			task.wait(Config.Economy.IncomeTickSeconds)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					local income = incomeOf(data)
					if income > 0 then
						data.Cash += income * Config.Economy.IncomeTickSeconds
						player:SetAttribute("Cash", data.Cash)
					end
				end
			end
		end
	end)
end

return AnimalService
