--!strict
-- Throw mode (GDD §1c). A player asks to enter while standing on their own
-- throwing spot; the server checks that, places them on the spot facing the
-- field and locks movement (no walking, jumping or turning). Leaving, dying,
-- respawning or leaving the game unlocks them. The state is published as the
-- player's "InThrowMode" attribute; ThrowService only accepts throws from
-- players in throw mode.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local PlotService = require(script.Parent.PlotService)

type Locked = {
	Humanoid: Humanoid,
	WalkSpeed: number,
	JumpPower: number,
	JumpHeight: number,
	AutoRotate: boolean,
	Connections: { RBXScriptConnection },
}

local ThrowModeService = {}

local ATTRIBUTE = "InThrowMode"
local locked: { [Player]: Locked } = {}

function ThrowModeService.isInThrowMode(player: Player): boolean
	return locked[player] ~= nil
end

local function exit(player: Player)
	local state = locked[player]
	if not state then
		return
	end
	locked[player] = nil
	for _, connection in state.Connections do
		connection:Disconnect()
	end
	local humanoid = state.Humanoid
	if humanoid.Parent then
		humanoid.WalkSpeed = state.WalkSpeed
		humanoid.JumpPower = state.JumpPower
		humanoid.JumpHeight = state.JumpHeight
		humanoid.AutoRotate = state.AutoRotate
	end
	if player.Parent then
		player:SetAttribute(ATTRIBUTE, false)
	end
end

local function enter(player: Player)
	if locked[player] then
		return
	end
	local plotIndex = PlotService.getPlotIndex(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not plotIndex
		or not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
	then
		return
	end
	if not Layout.isOnThrowSpot(plotIndex, root.Position, Config.ThrowMode.SpotValidationSlack) then
		return
	end

	local state: Locked = {
		Humanoid = humanoid,
		WalkSpeed = humanoid.WalkSpeed,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		AutoRotate = humanoid.AutoRotate,
		Connections = {},
	}
	locked[player] = state
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.AutoRotate = false

	-- Stand on the spot's centre, facing the field.
	local standHeight = humanoid.HipHeight + root.Size.Y / 2
	character:PivotTo(Layout.throwSpot(plotIndex) + Vector3.new(0, standHeight, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	table.insert(
		state.Connections,
		humanoid.Died:Connect(function()
			exit(player)
		end)
	)
	table.insert(
		state.Connections,
		character.AncestryChanged:Connect(function()
			if not character:IsDescendantOf(workspace) then
				exit(player)
			end
		end)
	)
	player:SetAttribute(ATTRIBUTE, true)
end

local function onRequest(player: Player, wantsIn: any)
	if typeof(wantsIn) ~= "boolean" then
		return -- malformed: drop silently
	end
	if wantsIn then
		enter(player)
	else
		exit(player)
	end
end

function ThrowModeService.start()
	Remotes.event("ThrowMode").OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(exit)
	local function onPlayer(player: Player)
		player:SetAttribute(ATTRIBUTE, false)
		player.CharacterAdded:Connect(function()
			exit(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return ThrowModeService
