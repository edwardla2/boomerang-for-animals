--!strict
-- Owns plot assignment. Builds the world, gives each joining player a free
-- plot (exposed to clients as the "PlotIndex" player attribute), spawns their
-- character on the platform and frees the plot when they leave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local WorldBuilder = require(script.Parent.Parent.World.WorldBuilder)

local PlotService = {}

local plots: { WorldBuilder.PlotParts } = {}
local owners: { [number]: Player } = {}

local assignedListeners: { (Player, number) -> () } = {}
local releasedListeners: { (Player, number) -> () } = {}

local EMPTY_LABEL = "Empty Plot"

function PlotService.getPlotIndex(player: Player): number?
	for index, owner in owners do
		if owner == player then
			return index
		end
	end
	return nil
end

function PlotService.getOwner(plotIndex: number): Player?
	return owners[plotIndex]
end

function PlotService.onAssigned(callback: (Player, number) -> ())
	table.insert(assignedListeners, callback)
end

function PlotService.onReleased(callback: (Player, number) -> ())
	table.insert(releasedListeners, callback)
end

local function assign(player: Player)
	for i = 1, Config.World.PlotCount do
		if not owners[i] then
			owners[i] = player
			plots[i].OwnerLabel.Text = player.DisplayName .. "'s Plot"
			player:SetAttribute("PlotIndex", i)
			for _, cb in assignedListeners do
				task.spawn(cb, player, i)
			end
			return
		end
	end
	warn("[PlotService] no free plot for", player.Name)
end

local function release(player: Player)
	local index = PlotService.getPlotIndex(player)
	if not index then
		return
	end
	owners[index] = nil
	plots[index].OwnerLabel.Text = EMPTY_LABEL
	for _, cb in releasedListeners do
		task.spawn(cb, player, index)
	end
end

function PlotService.init()
	plots = WorldBuilder.build()
	for _, plot in plots do
		plot.OwnerLabel.Text = EMPTY_LABEL
	end
end

function PlotService.start()
	local function onPlayer(player: Player)
		assign(player)
		-- A character that loaded before we assigned the plot spawned somewhere
		-- else; respawn it so it starts on the platform facing the lane.
		if player.Character and player.RespawnLocation then
			player:LoadCharacter()
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return PlotService
