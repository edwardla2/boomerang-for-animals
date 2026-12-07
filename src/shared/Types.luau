--!strict
-- Shared type definitions. No runtime logic lives here.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type ZonePalette = {
	TileA: Color3, -- checkerboard ground
	TileB: Color3,
	Rail: Color3,
	Sign: Color3,
	SignText: Color3,
}

export type ZoneDef = {
	Id: string,
	DisplayName: string,
	RangeRequired: number,
	Palette: ZonePalette,
}

export type RarityDef = {
	SpawnWeight: number,
	Speed: number, -- studs per second along the lane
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

-- Deterministic walk of one animal down a lane. Built from a seed so the
-- server and every client compute identical positions from the same inputs.
export type AnimalPath = {
	Origin: Vector3, -- lane origin (front edge of the throwing platform, ground level)
	StartZ: number, -- lane-local Z where the animal appears
	EndZ: number, -- lane-local Z where it despawns
	BaseX: number,
	Amp1: number,
	Freq1: number,
	Phase1: number,
	Amp2: number,
	Freq2: number,
	Phase2: number,
	Speed: number,
	SpawnTime: number, -- server time (workspace:GetServerTimeNow())
	Duration: number,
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

export type FlightPhase = "Outbound" | "Freeze" | "Return" | "Done"

export type CatchInfo = {
	AnimalId: string,
	Kind: string, -- AnimalDef.Id
	Elapsed: number, -- seconds after StartTime when the catch happens
}

-- Server -> clients. Rejections go only to the thrower.
export type ThrowResult = {
	Accepted: boolean,
	ClientThrowId: number,
	UserId: number,
	PlotIndex: number,
	Target: Vector3, -- clamped aim point actually used
	StartTime: number,
	Catch: CatchInfo?,
	RejectReason: string?,
}

return nil
