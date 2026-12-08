--!strict
-- The only place player data is loaded and saved (ProfileStore, session-locked).
-- Other services read and change data through get(); ProfileStore autosaves it.
-- onLoaded fires once a profile is ready; onRemoving fires before it is
-- released (last chance to write).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

export type SavedAnimal = {
	Kind: string,
	Size: string,
	Mutation: string,
	Slot: number, -- 0 = backpack, 1.. = pen cube
}

export type PlayerData = {
	Cash: number,
	NextId: number,
	Animals: { [string]: SavedAnimal }, -- keyed by "a<n>"
	PenCapacity: number,
	LastOnline: number, -- os.time() when the last session ended (0 = never)
	TotalCatches: number,
}

local TEMPLATE: PlayerData = {
	Cash = Config.Economy.StartingCash,
	NextId = 1,
	Animals = {},
	PenCapacity = Config.Pen.StartCapacity,
	LastOnline = 0,
	TotalCatches = 0,
}

local DataService = {}

local store = ProfileStore.New(Config.Data.StoreName, TEMPLATE)
local profiles: { [Player]: any } = {}
local loadedListeners: { (Player, PlayerData) -> () } = {}
local removingListeners: { (Player, PlayerData) -> () } = {}

function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data :: PlayerData else nil
end

function DataService.onLoaded(callback: (Player, PlayerData) -> ())
	table.insert(loadedListeners, callback)
	for player, profile in profiles do
		task.spawn(callback, player, profile.Data)
	end
end

function DataService.onRemoving(callback: (Player, PlayerData) -> ())
	table.insert(removingListeners, callback)
end

local function load(player: Player)
	local profile = store:StartSessionAsync(Config.Data.KeyPrefix .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		if player.Parent == Players then
			player:Kick("Your data couldn't load. Please rejoin.")
		end
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your data was opened on another server. Please rejoin.")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	for _, cb in loadedListeners do
		task.spawn(cb, player, profile.Data)
	end
end

local function release(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	for _, cb in removingListeners do
		local ok, err = pcall(cb, player, profile.Data)
		if not ok then
			warn("[DataService] onRemoving:", err)
		end
	end
	profile.Data.LastOnline = os.time()
	profiles[player] = nil
	profile:EndSession()
end

function DataService.start()
	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
end

return DataService
