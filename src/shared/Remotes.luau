--!strict
-- Single place that owns every RemoteEvent. The server creates them in init();
-- clients wait for them.
--
-- ThrowRequest  client -> server  (clientThrowId: number, target: Vector3, throwTime: number)
--               throwTime is the client's workspace:GetServerTimeNow() at release.
-- ThrowResult   server -> clients (Types.ThrowResult). Accepted throws go to everyone;
--               rejections only to the thrower.
-- ThrowMode     client -> server  (wantsIn: boolean). The server answers through the
--               player's "InThrowMode" attribute.
-- RevealDone    client -> server  (throwId: number) the thrower closed the catch reveal;
--               the held boomerang may return.
-- FlightUpdate  server -> clients (Types.FlightUpdate) a held boomerang now returns.
-- Inventory     server -> owner   (Types.InventorySnapshot) after every change.
-- AnimalAction  client -> server  (action: string, animalId: string?) Place / PickUp /
--               Equip / Sell / EquipBest / BuySlot / Carry / Uncarry.
-- Notice        server -> owner   (kind: string, amount: number?) "PenFull", "WelcomeBack",
--               "Sold", "NotEnoughCash", "Bought".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemoteName =
	"ThrowRequest"
	| "ThrowResult"
	| "ThrowMode"
	| "RevealDone"
	| "FlightUpdate"
	| "Inventory"
	| "AnimalAction"
	| "Notice"

local NAMES: { RemoteName } = {
	"ThrowRequest",
	"ThrowResult",
	"ThrowMode",
	"RevealDone",
	"FlightUpdate",
	"Inventory",
	"AnimalAction",
	"Notice",
}
local FOLDER_NAME = "Remotes"

local Remotes = {}

local function getFolder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing then
			return existing :: Folder
		end
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

-- Server only: create every remote up front so clients never wait forever.
function Remotes.init()
	assert(RunService:IsServer(), "Remotes.init is server-only")
	local folder = getFolder()
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
end

function Remotes.event(name: RemoteName): RemoteEvent
	local folder = getFolder()
	if RunService:IsServer() then
		local remote = folder:FindFirstChild(name)
		assert(remote, "Remote " .. name .. " missing; call Remotes.init() first")
		return remote :: RemoteEvent
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
