--!strict
-- Client entry point: start every controller in order.

local Controllers = script.Parent.Controllers
local ORDER = { "SpawnCamera", "AnimalRenderer", "ThrowController" }

for _, name in ORDER do
	local controller = require(Controllers:FindFirstChild(name) :: ModuleScript) :: any
	controller.start()
end
