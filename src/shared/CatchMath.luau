--!strict
-- Catch maths shared by the server (rolls) and clients (labels):
-- dice luck, size / mutation rolls, the egg's "[1 in N]" escalation, income,
-- sell value and pen prices. Rolling takes a Random so the server owns it.

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local AnimalCatalog = require(script.Parent.AnimalCatalog)

local CatchMath = {}

-- Five (Luck.DiceCount) dice, each 1..Faces.
function CatchMath.rollDice(rng: Random): { number }
	local dice = {}
	for i = 1, Config.Luck.DiceCount do
		dice[i] = rng:NextInteger(1, Config.Luck.Faces)
	end
	return dice
end

function CatchMath.luck(dice: { number }): number
	local product = 1
	for _, d in dice do
		product *= d
	end
	return product
end

-- Chances for each tier after luck: non-Normal chances x luck^Exponent,
-- scaled down to at most MaxBoostedShare in total; Normal (first) takes the rest.
function CatchMath.tierChances(order: { string }, defs: { [string]: Types.TierDef }, luck: number): { number }
	local factor = math.max(1, luck) ^ Config.Luck.Exponent
	local chances = { 0 }
	local total = 0
	for i = 2, #order do
		chances[i] = defs[order[i]].Chance * factor
		total += chances[i]
	end
	local cap = Config.Luck.MaxBoostedShare
	if total > cap then
		for i = 2, #order do
			chances[i] *= cap / total
		end
		total = cap
	end
	chances[1] = 1 - total
	return chances
end

local function rollTier(order: { string }, defs: { [string]: Types.TierDef }, luck: number, rng: Random): string
	local chances = CatchMath.tierChances(order, defs, luck)
	local r = rng:NextNumber()
	-- Rarest first so float rounding never hides them.
	for i = #order, 2, -1 do
		if r < chances[i] then
			return order[i]
		end
		r -= chances[i]
	end
	return order[1]
end

-- Base chance (no luck) of landing exactly on a tier.
local function baseChance(order: { string }, defs: { [string]: Types.TierDef }, name: string): number
	if name ~= order[1] then
		return defs[name].Chance
	end
	local rest = 1
	for i = 2, #order do
		rest -= defs[order[i]].Chance
	end
	return rest
end

-- 1-in-N odds of meeting this animal in its zone (rarity weight share / animals of that rarity).
function CatchMath.animalOdds(def: Types.AnimalDef): number
	local total = 0
	for _, rarity in Config.RarityOrder do
		if #AnimalCatalog.inZone(def.Zone, rarity) > 0 then
			total += Config.Rarities[rarity].SpawnWeight
		end
	end
	local share = Config.Rarities[def.Rarity].SpawnWeight / math.max(total, 1)
	local count = math.max(#AnimalCatalog.inZone(def.Zone, def.Rarity), 1)
	return math.max(1, count / share)
end

-- Egg escalation: the animal's own odds, then one rung per size tier up to
-- `size`, then the mutation. Each rung shows the odds of the result so far.
function CatchMath.steps(def: Types.AnimalDef, size: string, mutation: string): { Types.RevealStep }
	local odds = CatchMath.animalOdds(def)
	local steps: { Types.RevealStep } = { { Odds = odds } }
	local sizeIndex = table.find(Config.SizeOrder, size :: any) or 1
	local base = odds
	for i = 2, sizeIndex do
		local name = Config.SizeOrder[i]
		-- Passing rungs show "this size or bigger"; the last rung shows exactly the rolled size.
		local chance = baseChance(Config.SizeOrder, Config.Sizes, name)
		if i < sizeIndex then
			for j = i + 1, #Config.SizeOrder do
				chance += baseChance(Config.SizeOrder, Config.Sizes, Config.SizeOrder[j])
			end
		end
		odds = base / chance
		table.insert(steps, { Odds = odds, Size = name })
	end
	if mutation ~= Config.MutationOrder[1] then
		odds /= baseChance(Config.MutationOrder, Config.Mutations, mutation)
		table.insert(steps, { Odds = odds, Mutation = mutation })
	end
	for _, step in steps do
		step.Odds = math.max(1, math.floor(step.Odds + 0.5))
	end
	-- The number only ever climbs.
	for i = 2, #steps do
		steps[i].Odds = math.max(steps[i].Odds, steps[i - 1].Odds + 1)
	end
	return steps
end

function CatchMath.income(kind: string, size: string, mutation: string): number
	local def = AnimalCatalog.get(kind)
	if not def then
		return 0
	end
	local s = Config.Sizes[size] or Config.Sizes.Normal
	local m = Config.Mutations[mutation] or Config.Mutations.Normal
	return def.IncomePerSecond * s.Income * m.Income
end

function CatchMath.sellValue(kind: string, size: string, mutation: string): number
	return math.floor(CatchMath.income(kind, size, mutation) * Config.Economy.SellMultiplier + 0.5)
end

-- Price of the next pen cube, or nil at MaxCapacity.
function CatchMath.nextSlotPrice(capacity: number): number?
	local pen = Config.Pen
	if capacity >= pen.MaxCapacity then
		return nil
	end
	local bought = capacity - pen.StartCapacity
	return math.floor(pen.SlotPriceBase * pen.SlotPriceGrowth ^ bought + 0.5)
end

-- Full catch outcome (server).
function CatchMath.roll(def: Types.AnimalDef, rng: Random, luckMultiplier: number?): Types.CatchRoll
	local dice = CatchMath.rollDice(rng)
	local luck = CatchMath.luck(dice) * (luckMultiplier or 1)
	local size = rollTier(Config.SizeOrder, Config.Sizes, luck, rng)
	local mutation = rollTier(Config.MutationOrder, Config.Mutations, luck, rng)
	return {
		Dice = dice,
		Luck = luck,
		Size = size,
		Mutation = mutation,
		Steps = CatchMath.steps(def, size, mutation),
		Income = CatchMath.income(def.Id, size, mutation),
	}
end

-- 1.2K / 3.4M / 5.6B (GDD §9).
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }
function CatchMath.short(n: number): string
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	if i == 1 then
		-- Small incomes keep one decimal ($2.5/s, not $3/s).
		if n < 10 and n ~= math.floor(n) then
			return sign .. (string.format("%.1f", math.floor(n * 10) / 10):gsub("%.0$", ""))
		end
		return sign .. tostring(math.floor(n))
	end
	local text = if n >= 100 then string.format("%d", math.floor(n)) else string.format("%.1f", math.floor(n * 10) / 10)
	text = text:gsub("%.0$", "")
	return sign .. text .. SUFFIXES[i]
end

-- 12,345
function CatchMath.commas(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
end

return CatchMath
