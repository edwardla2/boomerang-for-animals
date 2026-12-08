--!strict
-- Server entry point. init(): create state and wire listeners. start(): begin work.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Services = script.Parent.Services
local ORDER = { "PlotService", "DataService", "LaneService", "ThrowModeService", "AnimalService", "ThrowService" }

Remotes.init()

local loaded = {}
for _, name in ORDER do
	loaded[name] = require(Services:FindFirstChild(name) :: ModuleScript) :: any
end
for _, name in ORDER do
	if loaded[name].init then
		loaded[name].init()
	end
end
for _, name in ORDER do
	if loaded[name].start then
		loaded[name].start()
	end
end
print("[Server] started:", table.concat(ORDER, ", "))
