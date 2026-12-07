--!strict
-- Lookups over Config.Animals.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

type AnimalDef = Types.AnimalDef

local AnimalCatalog = {}

local byId: { [string]: AnimalDef } = {}
local byZoneRarity: { [number]: { [string]: { AnimalDef } } } = {}

for _, def in Config.Animals do
	assert(not byId[def.Id], "duplicate animal id " .. def.Id)
	byId[def.Id] = def
	local zone = byZoneRarity[def.Zone] or {}
	byZoneRarity[def.Zone] = zone
	local list = zone[def.Rarity] or {}
	zone[def.Rarity] = list
	table.insert(list, def)
end

function AnimalCatalog.get(id: string): AnimalDef?
	return byId[id]
end

function AnimalCatalog.inZone(zone: number, rarity: string): { AnimalDef }
	local z = byZoneRarity[zone]
	return (z and z[rarity]) or {}
end

-- Footprint radius used for hit tests.
function AnimalCatalog.radius(def: AnimalDef): number
	return math.max(def.Size.X, def.Size.Z) / 2
end

return AnimalCatalog
