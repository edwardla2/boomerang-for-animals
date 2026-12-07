--!strict
-- After each spawn, wait for the server to place the character on its plot,
-- then point the camera out over the field from behind the character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local SpawnCamera = {}

local localPlayer = Players.LocalPlayer

local function onCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", Config.Camera.SpawnSettleTimeout) :: BasePart?
	local plotIndex = localPlayer:GetAttribute("PlotIndex")
	if not root or typeof(plotIndex) ~= "number" then
		return
	end
	local origin = Layout.plotOrigin(plotIndex)
	local deadline = os.clock() + Config.Camera.SpawnSettleTimeout
	-- Placed = horizontally over our own platform (just behind the plot origin).
	while os.clock() < deadline do
		local flat = Vector3.new(root.Position.X - origin.X, 0, root.Position.Z - origin.Z)
		if flat.Magnitude <= Config.World.PlatformSize.Z / 2 + Config.Camera.SpawnSettleDistance then
			break
		end
		RunService.Heartbeat:Wait()
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local c = Config.Camera
	local eye = root.Position + Vector3.new(0, c.SpawnHeight, -c.SpawnBackDistance)
	camera.CFrame = CFrame.lookAt(eye, root.Position + Vector3.new(0, 0, c.SpawnLookAhead))
end

function SpawnCamera.start()
	localPlayer.CharacterAdded:Connect(onCharacter)
	if localPlayer.Character then
		task.spawn(onCharacter, localPlayer.Character)
	end
end

return SpawnCamera
