--!strict
-- Per-plot animal spawning across each field's zone bands. Each animal is server state plus a replicated
-- Configuration in ReplicatedStorage.LaneAnimals carrying the inputs to
-- AnimalPath (Kind, Plot, Zone, Seed, Speed, SpawnTime). Clients animate from
-- those; nothing moves over the network after spawn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local AnimalPath = require(ReplicatedStorage.Shared.AnimalPath)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local PlotService = require(script.Parent.PlotService)

export type AnimalRecord = {
	Id: string,
	PlotIndex: number,
	Zone: number,
	Def: Types.AnimalDef,
	Path: Types.AnimalPath,
	Radius: number,
	Instance: Configuration,
}

local LaneService = {}

local FOLDER_NAME = "LaneAnimals"
local MAX_SEED = 2 ^ 31 - 1

local folder: Folder
local rng = Random.new()
local idCounter = 0
local animalsByPlot: { [number]: { [string]: AnimalRecord } } = {}
local nextSpawnAt: { [number]: { [number]: number } } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rollRarity(): string
	local total = 0
	for _, rarity in Config.RarityOrder do
		total += Config.Rarities[rarity].SpawnWeight
	end
	local roll = rng:NextNumber(0, total)
	for _, rarity in Config.RarityOrder do
		roll -= Config.Rarities[rarity].SpawnWeight
		if roll <= 0 then
			return rarity
		end
	end
	return Config.RarityOrder[#Config.RarityOrder]
end

local function pickAnimal(zone: number): Types.AnimalDef?
	local list = AnimalCatalog.inZone(zone, rollRarity())
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

local function spawnAnimal(plotIndex: number, zone: number, spawnTime: number): AnimalRecord?
	local animals = animalsByPlot[plotIndex]
	local def = pickAnimal(zone)
	if not animals or not def then
		return nil
	end
	idCounter += 1
	local id = "A" .. idCounter
	local seed = rng:NextInteger(1, MAX_SEED)
	local speed = Config.Rarities[def.Rarity].Speed
	local path = AnimalPath.new(plotIndex, zone, speed, seed, spawnTime)

	local inst = Instance.new("Configuration")
	inst.Name = id
	inst:SetAttribute("Kind", def.Id)
	inst:SetAttribute("Plot", plotIndex)
	inst:SetAttribute("Zone", zone)
	inst:SetAttribute("Seed", seed)
	inst:SetAttribute("Speed", speed)
	inst:SetAttribute("SpawnTime", spawnTime)
	inst.Parent = folder

	local record: AnimalRecord = {
		Id = id,
		PlotIndex = plotIndex,
		Zone = zone,
		Def = def,
		Path = path,
		Radius = AnimalCatalog.radius(def),
		Instance = inst,
	}
	animals[id] = record
	return record
end

local function countInZone(plotIndex: number, zone: number): number
	local n = 0
	for _, record in animalsByPlot[plotIndex] do
		if record.Zone == zone then
			n += 1
		end
	end
	return n
end

local function openLane(plotIndex: number)
	animalsByPlot[plotIndex] = {}
	nextSpawnAt[plotIndex] = {}
	local t = now()
	local s = Config.Spawning
	for zone = 1, Config.World.ActiveZoneCount do
		nextSpawnAt[plotIndex][zone] = t + s.IntervalSeconds
		if s.PrewarmOnAssign then
			-- Backdate spawns so the field already looks lived-in. Animals whose
			-- backdated walk would already be over are simply skipped.
			for k = 0, s.MaxAnimalsPerZone - 1 do
				local record = spawnAnimal(plotIndex, zone, t - k * s.PrewarmSpacingSeconds)
				if record and not AnimalPath.isActive(record.Path, t) then
					record.Instance:Destroy()
					animalsByPlot[plotIndex][record.Id] = nil
				end
			end
		end
	end
end

local function closeLane(plotIndex: number)
	local animals = animalsByPlot[plotIndex]
	if animals then
		for _, record in animals do
			record.Instance:Destroy()
		end
	end
	animalsByPlot[plotIndex] = nil
	nextSpawnAt[plotIndex] = nil
end

local function tick()
	local t = now()
	local s = Config.Spawning
	for plotIndex, animals in animalsByPlot do
		-- Keep records MaxRewindSeconds past their walk so rewound hit tests still see them.
		for id, record in animals do
			if t > record.Path.SpawnTime + record.Path.Duration + Config.Throw.MaxRewindSeconds then
				record.Instance:Destroy()
				animals[id] = nil
			end
		end
		for zone = 1, Config.World.ActiveZoneCount do
			if t >= nextSpawnAt[plotIndex][zone] then
				nextSpawnAt[plotIndex][zone] = t + s.IntervalSeconds
				if countInZone(plotIndex, zone) < s.MaxAnimalsPerZone then
					spawnAnimal(plotIndex, zone, t)
				end
			end
		end
	end
end

-- Uncaught animals in a plot's field (may include ones not yet/no longer walking;
-- callers check AnimalPath.isActive at the time they care about).
function LaneService.getAnimals(plotIndex: number): { AnimalRecord }
	local list = {}
	local animals = animalsByPlot[plotIndex]
	if animals then
		for _, record in animals do
			table.insert(list, record)
		end
	end
	return list
end

-- Mark an animal caught at server time `catchTime`. Clients keep showing it
-- until then; the replica is removed shortly after.
function LaneService.claim(record: AnimalRecord, catchTime: number)
	local animals = animalsByPlot[record.PlotIndex]
	if not animals or animals[record.Id] ~= record then
		return
	end
	animals[record.Id] = nil
	record.Instance:SetAttribute("CaughtAt", catchTime)
	local delay = math.max(0, catchTime - now()) + Config.Spawning.CaughtRemoveDelay
	task.delay(delay, function()
		record.Instance:Destroy()
	end)
end

function LaneService.init()
	local f = Instance.new("Folder")
	f.Name = FOLDER_NAME
	f.Parent = ReplicatedStorage
	folder = f
	-- Registered in init so they exist before PlotService.start assigns anyone.
	PlotService.onAssigned(function(_player, plotIndex)
		openLane(plotIndex)
	end)
	PlotService.onReleased(function(_player, plotIndex)
		closeLane(plotIndex)
	end)
end

function LaneService.start()
	task.spawn(function()
		while true do
			tick()
			task.wait(Config.Spawning.TickSeconds)
		end
	end)
end

return LaneService
