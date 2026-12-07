--!strict
-- Lookups over Config.Animals. Sizes of animals with voxel art are derived here.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local VoxelArt = require(script.Parent.VoxelArt)
local VoxelBuilder = require(script.Parent.VoxelBuilder)

type AnimalDef = Types.AnimalDef

local AnimalCatalog = {}

local byId: { [string]: AnimalDef } = {}
local byZoneRarity: { [number]: { [string]: { AnimalDef } } } = {}

for _, def in Config.Animals do
	assert(not byId[def.Id], "duplicate animal id " .. def.Id)
	-- Animals with voxel art take their size from the art, so footprint,
	-- hop height and carry offsets match what players see.
	local art = VoxelArt.Animals[def.Id]
	if art then
		def.Size = VoxelBuilder.extents(art, VoxelBuilder.unitFor(art, Config.AnimalStyle.VoxelUnit))
	end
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
