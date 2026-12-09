--!strict
-- Client entry point: start every controller in order.

local Controllers = script.Parent.Controllers
local ORDER = {
	"SpawnCamera",
	"ThrowPose",
	"CatchFX",
	"ThrowModeController",
	"HudController",
	"RevealController",
	"CollectionUI",
	"AnimalRenderer",
	"ThrowController",
	"AimController",
	"PromptController",
	"WorldLabels",
}

for _, name in ORDER do
	local controller = require(Controllers:FindFirstChild(name) :: ModuleScript) :: any
	controller.start()
end
