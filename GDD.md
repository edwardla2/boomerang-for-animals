# Boomerang For Animals — Game Design Doc

**One line:** Throw a boomerang down a lane of wandering animals. It curves out, grabs one, and flies back carrying it. Animals sit in your pen making money every second. Spend it to throw farther and catch rarer animals.

**Inspired by:** Snipe For Animals (same structure: lane → pen → $/sec → range gates → new zones). **Our twist:** the boomerang *returns with the animal*. That return trip is the identity of the game, so it must feel great.

**Ship target:** playable public version in ~2 weeks. Speed beats polish; the "For Animals" trend is live now.

---

## 1. Core loop

1. **Aim + time**: press and hold to aim; a timing meter bounces while you hold. Release to throw at the meter's current distance (§1a).
2. **Catch**: the boomerang flies to the target point. If an animal is there when it arrives, it's caught.
3. **Luck roll**: on catch, roll for a mutation (Gold / Diamond / Rainbow).
4. **Return**: the boomerang flies back carrying the animal; it goes into your backpack and auto-places into the pen if there's a free slot.
5. **Earn**: pen animals generate $/sec.
6. **Upgrade**: better boomerangs, training targets, pen slots → more Range → unlock the next zone → rarer animals.

### 1a. Throw mechanic (aim + timing meter)

- **Hold to aim.** Pressing and holding (mouse or finger) enters aim mode. The aim direction follows the pointer, limited to an angle either side of straight down your lane.
- **Bouncing timing meter.** While you hold, a meter sweeps 0 → max → 0 → max continuously (ping-pong). It is a big, chunky vertical bar on the left side of the screen, readable on a phone. Sweep speed and easing shape live in Config (one sweep ≈ 1.2s).
- **Target circle.** A circle on the ground marks the target. It slides in and out along the aim direction in sync with the meter, in real time.
- **Release throws** at the meter's current distance. The meter's max is your reach: in M1 it's the end of the Meadow; from M2 it's capped by your Range (§3).
- **Catching:** catch only at the target point at the boomerang's arrival time: the animal nearest the target within the hit radius. The server validates the target and decides the catch, rewinding up to 250 ms for lag.
- **Character:** a simple throw animation plays on release. No arm wind-up while holding; the meter is screen UI, not on the character.

### 1b. Catch juice

- **Release:** the camera briefly follows the boomerang outward, then eases back.
- **Catch:** freeze-frame + screen flash + speed lines, then the boomerang returns carrying the animal.
- **Miss:** the boomerang returns empty; no flash.
- **M2 adds:** the dice luck roll (§5) and a reveal card for the caught animal.

## 2. World layout

- **Server size:** 6 players.
- **Each player owns a plot** (pen + throwing platform) with **their own lane** in front of it. Lanes are parallel, side by side. No stealing, no fighting over animals.
- **Lane:** a long straight path split into zones by distance. Animals spawn at the far end of each zone and wander along the lane, then despawn.
- **Throwing platform:** at the near end of the lane, with training targets off to the side.

## 3. Zones

The lane's physical length is fixed. **Range** is an abstract stat that gates which zones you can hit. Your reach is the far end of the last zone you've unlocked; the timing meter's max (and so the target circle) never goes past it. The gate sign of the next locked zone shows how far you are from unlocking it.

| # | Zone | Range needed | Notes |
|---|------|--------------|-------|
| 1 | Meadow | 0 | Start zone |
| 2 | Forest | 1,000 | |
| 3 | Savanna | 25,000 | **MVP ends here** |
| 4 | Arctic | 500,000 | Post-launch update |
| 5 | Jungle | 10,000,000 | Post-launch update |

Each zone is about 120 studs long. A sign at each zone gate shows `FOREST 640 / 1,000`.

## 4. Animals (MVP: 21, 7 per zone)

Rarity spawn weights per zone: Common 60%, Uncommon 25%, Rare 10%, Epic 4%, Legendary 1%.

| Zone | Common | Common | Uncommon | Uncommon | Rare | Epic | Legendary |
|------|--------|--------|----------|----------|------|------|-----------|
| Meadow | Bunny $1/s | Chicken $2/s | Sheep $5/s | Pig $7/s | Fox $15/s | Owl $40/s | Golden Deer $150/s |
| Forest | Squirrel $30/s | Hedgehog $45/s | Raccoon $100/s | Wolf $140/s | Bear $350/s | Moose $900/s | Spirit Stag $3K/s |
| Savanna | Meerkat $600/s | Zebra $900/s | Gazelle $2K/s | Hyena $2.8K/s | Giraffe $7K/s | Lion $18K/s | Sun Elephant $60K/s |

- Rarer animals move faster: Common 6 studs/s → Legendary 14 studs/s.
- Rarity glow: Uncommon green, Rare blue, Epic purple, Legendary gold with particles.
- Rarity tag: Rare and above float a chunky tag (**RARE** / **EPIC** / **LEGENDARY**) in the rarity colour, with the animal's name. Commons and Uncommons show no name or tag (Uncommons keep their green glow).
- Every animal is a voxel model built from cubes (§14).
- Legendary spawns trigger a server-wide message: "A Golden Deer appeared in Kova's lane!"

## 5. Mutations (luck roll on every catch)

| Mutation | Base chance | Income multiplier | Look |
|----------|-------------|-------------------|------|
| Normal | rest | x1 | — |
| Gold | 5% | x2 | gold texture |
| Diamond | 1% | x4 | cyan sparkle |
| Rainbow | 0.1% | x10 | animated rainbow |

Luck multipliers (VIP, boosts, Lucky Throw) scale these chances. Show a quick 3-dice roll animation on catch (~0.8s) so the roll feels like an event, then a reveal card for the caught animal (M2).

## 6. Boomerangs (shop)

| Boomerang | Price | Training gain | Throw cooldown | Special |
|-----------|-------|---------------|----------------|---------|
| Stick | starter | x1 | 1.2s | — |
| Wooden | $500 | x2 | 1.1s | — |
| Bone | $5K | x4 | 1.0s | — |
| Steel | $50K | x8 | 0.9s | — |
| Golden | $500K | x16 | 0.8s | +10% luck |
| Crystal | $5M | x32 | 0.7s | 10% chance to catch 2 animals |

## 7. Range training

- Training targets sit beside the platform. Each hit on a target gives Range = `target base × boomerang multiplier`.
- Targets are bought as upgrades: Straw ($0, +1), Wood ($1K, +5), Stone ($20K, +25), Iron ($400K, +125), Gold ($8M, +600).
- Throwing at targets uses the same throw-and-return animation, so it should still feel good.

## 8. Pen

- Starts with **6 slots**. Each extra slot costs `500 × 1.6^(slots bought)`.
- **Equip Best** button fills the pen with your highest earners and moves the rest to the backpack.
- Each pen animal shows a floating `$/s` label. Your total $/s floats above your avatar.
- Selling: an animal can be sold for 60× its $/s.

## 9. Economy rules

- Income ticks every 1s on the server.
- **Offline earnings:** 50% of $/s, capped at 8 hours, shown in a "Welcome back! +$X" popup.
- Number format: 1.2K, 3.4M, 5.6B.
- **Rebirth:** post-launch.

## 10. Monetization

**Gamepasses (one-time)**
- 2x Money: ~199 R$
- Auto Throw (throws automatically at the best reachable animal): ~149 R$
- +10 Pen Slots: ~299 R$
- VIP (1.5x luck, chat tag, gold name): ~399 R$

**Developer products (repeatable)**
- Lucky Throw (next catch has 10x mutation luck): ~49 R$
- 2x Luck, 15 min: ~99 R$
- 2x Training, 15 min: ~79 R$

**Free hooks**
- Codes box in the shop (launch codes give 2x Money or 2x Training for 5 min).
- Free chest: like the game + join the group → 2x Money for 15 min.
- A new code each time the game hits a like milestone.

## 11. Tech architecture

**Rule #1: the server decides everything that matters.** Client sends intent; server validates and decides.

- **Throw flow:** client sends `ThrowRequest(targetPoint, throwTime)` → server checks cooldown, ownership, and that the target is in the player's lane within their reach → at the boomerang's arrival time the server picks the animal nearest the target within the hit radius (rewinding up to 250 ms for lag) → server removes it from the lane, rolls mutation, adds to inventory → server tells all clients to play the throw/return animation with that result. The timing meter is client-only presentation: any distance inside your reach is a legal target, so the server doesn't need to check meter timing.
- **Saves:** ProfileStore (session-locked). Never raw DataStore calls scattered around.
- **Config:** every number in this doc lives in one shared `Config` module. No magic numbers in services.
- **Purchases:** `ProcessReceipt` handled in one MonetizationService, idempotent.

**Services (server):** DataService, LaneService (per-player spawning), ThrowService, PenService (income tick, offline earnings), ShopService, TrainingService, MonetizationService, CodesService.
**Controllers (client):** AimController (hold-to-aim input, timing meter UI, target circle), ThrowController (boomerang flights), CatchFX (camera follow, freeze-frame, flash, speed lines), AnimalRenderer, UIController.

**Platforms:** mobile first. Big hold-to-aim, readable UI, works on small phones.

## 12. Milestones

| # | Days | Goal | Done when |
|---|------|------|-----------|
| 1 | 1–3 | **Feel:** plot, lane, animal spawning, hold-to-aim + timing meter throw → curve → catch at target → return carrying animal, server-validated; catch juice (§1b); voxel art style (§14) for the world, Meadow animals, boomerang and throw UI | Throwing and catching is fun with zero progression |
| 2 | 4–7 | **Economy:** inventory, pen, $/s, saves, Range, training, 3 zones, 21 animals, mutations, boomerang shop | 30 minutes of play feels like real progress |
| 3 | 8–10 | **Money + polish:** gamepasses, products, codes, free chest, tutorial arrow, mobile UI, sounds and VFX | A new player understands it in 10 seconds on a phone |
| 4 | 11–14 | **Launch:** thumbnail (2–3 versions), icon, description, publish | It's live |

## 13. After launch

- Watch: day-1 retention, average session length, thumbnail click-through rate.
- Ads: ~$35 test campaign after the first-minute problems are fixed; scale only if retention holds.
- Clips of rare catches on TikTok / Shorts daily.
- Weekly update: new zone, new animals, or an event.

## 14. Art style: voxel / Lego

The look is blocky toy bricks, in the same family as Snipe For Animals.

- **Blocks:** studded block textures on top faces; everything reads as stacked bricks.
- **Ground:** checkerboard tiles (two shades per zone).
- **Colour:** very saturated. Each zone has its own palette (ground pair, rails, signs, props): Meadow bright greens, Forest deep greens and browns, Savanna yellows and oranges.
- **Animals:** voxel models built from cubes in code. One module builds each animal from a small block layout (offsets, sizes, colour keys) plus a palette; no mesh assets. Rarity shows as a floating tag (§4).
- **Boomerang:** voxel too: chunky, bright, spinning.
- **UI:** fat outlined cartoon font (LuckiestGuy for headings and big numbers, FredokaOne for small text), chunky colourful buttons with thick outlines and a drop shadow.
