--!strict
-- Shared type definitions. No runtime logic lives here.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type ZonePalette = {
	TileA: Color3, -- checkerboard ground
	TileB: Color3,
	Rail: Color3,
	SignText: Color3, -- zone colour of the outlined band sign text
	Canyon: CanyonPalette,
}

export type CanyonPalette = {
	CliffA: Color3,
	CliffB: Color3,
	Leaf: Color3,
	Leaf2: Color3,
	Decor: { [string]: number }, -- decoration kind -> weight
}

export type Framing = {
	Right: number,
	Up: number,
	Back: number,
	LookAhead: number,
	LookRight: number,
	FieldOfView: number,
}

export type ButtonColors = {
	Top: Color3, -- gradient top (lighter)
	Bottom: Color3, -- gradient bottom (darker)
	Border: Color3,
	Lip: Color3, -- 3D bottom lip
}

export type ColorStop = {
	At: number, -- 0..1 along a bar
	Color: Color3,
}

export type ZoneDef = {
	Id: string,
	DisplayName: string,
	RangeRequired: number,
	Palette: ZonePalette,
}

export type RarityDef = {
	SpawnWeight: number,
	Speed: number, -- sideways walk speed, studs per second
	GlowColor: Color3?, -- nil = no glow
	Particles: boolean,
}

export type AnimalDef = {
	Id: string,
	DisplayName: string,
	Zone: number, -- index into Config.Zones
	Rarity: Rarity,
	IncomePerSecond: number,
	Color: Color3,
	Size: Vector3, -- placeholder body size; footprint radius is derived from X/Z
}

-- Deterministic sideways walk of one animal across its field band. Built from
-- a seed so the server and every client compute identical positions.
export type AnimalPath = {
	Origin: Vector3, -- plot origin (front edge of the throwing platform, ground level)
	RowZ: number, -- plot-local Z of the walking row
	Dir: number, -- +1 = starts at the left edge (-X) walking +X; -1 = the reverse
	HalfWidth: number, -- turning points at plot-local X = +-HalfWidth
	Crossings: number,
	WobbleAmp: number,
	WobbleFreq: number,
	WobblePhase: number,
	Speed: number,
	SpawnTime: number, -- server time (workspace:GetServerTimeNow())
	Duration: number,
}

-- How one boomerang tier looks (Config.BoomerangLooks). Effect names an
-- extra visual layer added by BoomerangBuilder ("None" until elemental tiers).
export type BoomerangEffect = "None" | "Fire" | "Ice" | "Lightning"

export type BoomerangLook = {
	BodyColor: Color3,
	BodyMaterial: Enum.Material,
	BodyReflectance: number,
	EdgeColor: Color3, -- neon edges, core and glow light
	TrailColor: Color3,
	TrailBrightness: number,
	LightRange: number, -- glow PointLight (0 = none)
	LightBrightness: number,
	Effect: BoomerangEffect,
}

export type BoomerangDef = {
	Id: string,
	DisplayName: string,
	Look: BoomerangLook,
}

-- One boomerang flight: out along a curve, optional catch + freeze, then back.
export type Flight = {
	Origin: Vector3,
	Target: Vector3,
	StartTime: number, -- server time the throw left the hand
	OutboundTime: number, -- seconds to reach Target if nothing is caught
	OutboundWidth: number,
	Caught: boolean,
	TurnTime: number, -- elapsed seconds when the boomerang turns around
	TurnPoint: Vector3,
	FreezeTime: number, -- hold at TurnPoint (freeze-frame on catch, 0 otherwise)
	ReturnTime: number,
}

-- Server -> clients: a held boomerang (catch reveal) now returns.
export type FlightUpdate = {
	UserId: number,
	ThrowId: number,
	FreezeTime: number,
}

export type FlightPhase = "Outbound" | "Freeze" | "Return" | "Done"

export type SizeName = "Normal" | "Big" | "Large" | "Huge" | "Giant"
export type MutationName = "Normal" | "Gold" | "Diamond" | "Rainbow"

-- One size or mutation tier (Config.Sizes / Config.Mutations).
export type TierDef = {
	Chance: number, -- base chance before luck (Normal = the rest)
	Income: number, -- income multiplier
	Scale: number, -- model scale
	Word: string, -- shown on eggs, cards and lists ("" for Normal)
	Color: Color3,
}

-- One rung of the egg escalation: "[1 in Odds]", optionally a new size word or mutation.
export type RevealStep = {
	Odds: number,
	Size: string?,
	Mutation: string?,
}

-- Server-decided outcome of a catch (dice, luck, rolls, escalation).
export type CatchRoll = {
	Dice: { number },
	Luck: number,
	Size: string,
	Mutation: string,
	Steps: { RevealStep },
	Income: number, -- $/s of the caught animal
}

export type CatchInfo = {
	AnimalId: string,
	Kind: string, -- AnimalDef.Id
	Elapsed: number, -- seconds after StartTime when the catch happens
	Roll: CatchRoll?,
}

-- An animal the player owns. Slot 0 = backpack, 1.. = pen tower cube.
export type OwnedAnimal = {
	Id: string,
	Kind: string,
	Size: string,
	Mutation: string,
	Slot: number,
}

-- Server -> owner: everything the client shows about the collection.
export type InventorySnapshot = {
	Animals: { OwnedAnimal },
	PenCapacity: number,
	NextSlotPrice: number?, -- nil = maxed
	Carrying: string?, -- animal id held in the hands (hotbar)
}

-- Server -> clients. Rejections go only to the thrower.
export type ThrowResult = {
	Accepted: boolean,
	ClientThrowId: number,
	ThrowId: number, -- server id (FlightUpdate refers to it)
	UserId: number,
	PlotIndex: number,
	Target: Vector3, -- clamped aim point actually used
	StartTime: number,
	Catch: CatchInfo?,
	RejectReason: string?,
}

return nil
