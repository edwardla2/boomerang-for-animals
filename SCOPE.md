# Scope: locked decisions (Dec 7)

These decisions are **locked**. GDD.md holds the details and the numbers; where the two disagree, this file wins until GDD.md is updated to match. Don't redesign any of this without the user's OK.

**Reference game:** Snipe For Animals. When something isn't specified, do what Snipe does.
**Where we deliberately differ:** a boomerang instead of a gun, a **bouncing timing meter** for distance, an **over-the-shoulder anime-style throw**, and animals that **cross sideways** through horizontal zone bands.

---

## Process rule (to stop redesign loops)

1. **Before building any system the player can see**, write a 5–10 line "look & feel" note: what it looks like, what Snipe does, where we differ, and which Config values control it. **Wait for the user's OK.**
2. **After each milestone**, the user playtests and records a clip before the next milestone starts.
3. Feel, numbers and prices live in Config. Tune them after playtests; don't redesign.

---

## Launch content

- **3 zones** (Meadow, Forest, Savanna) and **21 animals**, 7 per zone.
- **Cash is the only currency.** Robux covers premium items.
- **First update, about a week after launch:** a Winter/Snow zone with festive animals.

## Systems

### 1. Throw mode *(M1, done)*
Throwing spot → THROW prompt → swoop cinematic → over-the-shoulder, locked in place → hold to aim, release on the bouncing meter → anime throw → LEAVE button. See GDD §1a–1c.

### 2. Catch reveal *(Snipe-style, full; M2; revised Dec 7 from `assets/reference/snipe/`)*
The reveal now starts **during the flight**, and the animal is hidden in an **egg** that escalates before it hatches.
1. **Flight + dice luck roll:** on a catch, the thrower's camera rides the boomerang (slowed down for them only). The screen dims and a white wind vortex wraps the path. **5 golden dice** tumble in one at a time and land in a row; each pops its multiplier into the top `Luck xN` counter, which rolls up live. The total slams in huge and rainbow, then shrinks back to the top. Then **zone name pills** fade in and out as the boomerang passes each zone.
2. **Mystery egg escalation:** at the hit spot a voxel egg with light rays shows `[1 in N]`. It climbs in steps (size words BIG / LARGE / HUGE / GIANT, then mutation), and each step grows or recolours the egg with a camera punch-in. Commons resolve fast with few or no steps.
3. **Hatch + reveal card:** the egg bursts, and the animal appears with rays behind it. The name types in letter by letter, followed by the rarity word, the mutation tag, `+$X/s`, a big size word, confetti and TAP TO CONTINUE.
4. **Return:** the boomerang flies back carrying the animal, which goes into the backpack/hotbar.

The mutation and size rolls are boosted by Luck xN. Tapping fast-forwards the current step. Bigger results get more steps and more fanfare.

### 3. Size variants *(BIG added Dec 7)*
| Size | Chance | Income | Scale |
|---|---|---|---|
| Normal | 65% | x1 | 1.0 |
| Big | 20% | x1.25 | 1.15 |
| Large | 10% | x1.5 | 1.3 |
| Huge | 4.5% | x3 | 1.7 |
| Giant | 0.5% | x10 | 2.3 |

**Luck:** Luck xN is the product of 5 real d6 (x1 to x7,776). It boosts the size and mutation odds softly: every non-Normal chance is multiplied by `luck^0.3` (in Config), then renormalised.

### 4. Pen: lattice tower *(changed from pedestals Dec 7, like the Snipe frames)*
- A **tall lattice tower** of stacked open voxel cubes stands in the pen behind the throwing platform. Each placed animal sits in its own cube with a floating `$/s` label.
- You **carry** a caught animal (hotbar) into the pen to place it. Placing one when every cube is taken shows a red **`Pen full!`** banner.
- A **capacity sign** next to the tower (wooden board, `🐾 6 > 7`, red price pill) buys one more cube.
- The **My Animals** panel lists what's on your plot (PICK UP / SELL) and in your backpack (EQUIP / SELL), with EQUIP BEST at the bottom.

### 5. Range via targets
- A **target stand** sits beside the throwing spot. In throw mode you can aim at the targets.
- Each hit adds Range = `target tier × boomerang multiplier`. Better targets are bought in the shop.
- Range gates the zone bands. The gate sign shows progress, e.g. `FOREST 640 / 1,000`. The meter's max reach equals your Range.

### 6. Lucky Throw meter
- **Every 15 throws**, the next throw is a Lucky Throw with x5 luck.
- The counter sits top-right, like Snipe's "Lucky Snipe".
- A developer product fills it instantly.

### 7. Index (collection book)
- Index button on the left.
- A grid per zone shows every animal (silhouette until caught) and which mutations you've found.
- **Completing a zone's set** gives a permanent +10% cash bonus.

### 8. Daily quests
- 3 per day from a pool: catch N animals, catch a Rare+, hit targets N times, earn $X.
- Rewards: cash scaled to your income, plus a Lucky Throw charge.
- They reset at 00:00 UTC.

### 9. Shop
Tabs:
- **Boomerangs:** Steel Fang is the starter. Each tier has its own look; later tiers are elemental (fire / ice / lightning).
- **Targets**
- **Pen slots**
- **Passes**
- **Boosts**

Codes go at the bottom of the shop.

### 10. HUD (Snipe-style layout) *(moved into M1, Dec 7)*
The full layout is built in M1. Values that don't exist yet (cash, $/s, Range, Lucky Throw, Shop, Index, Quests) show placeholders; tapping one shows "Coming soon!". Each gets wired up in the milestone that builds its system.
- **Top-centre:** "RANGE: <value>" and a "NEXT: <zone>" progress bar.
- **Left:** big Shop, Index and Quests buttons.
- **Bottom-left:** cash and $/s, each with an icon.
- **Top-right:** Lucky Throw badge with a counter.
- Icons are simple shapes or our own drawings. Nothing is copied.

**UI style (decided Dec 7): the standard Roblox simulator look, matching Snipe's feel.** Build it with Roblox built-ins only; don't copy Snipe's images or icons.
- **Font: FredokaOne everywhere.** No LuckiestGuy.
- **Text:** white fill, thick black `UIStroke` (~2.5–3px, scaled with size, round joins), no shadow. In label/value pairs the label is white and the value coloured, e.g. "RANGE: **725K**" with the value in red.
- **Buttons:** rounded pills with a vertical gradient (lighter top, darker bottom), a darker border and a darker "bottom lip" for a 3D look. They shrink slightly when pressed. Primary buttons are red, small secondary buttons blue.
- **Progress bars** (POWER meter, zone progress): a dark rounded track with a black stroke, a bright gradient fill, and white outlined text inside.
- **Badges:** gradient pill panels with an icon overlapping the left edge, and small dark pills for counts.
- **World text** (zone signs, rarity tags): coloured outlined text only, with no boards or backgrounds. RARE is blue, EPIC purple, LEGENDARY gold. A rarity tag is one bold word with a minimum on-screen size. Zone signs are big.
- **Pop-ups** ("+500", banners) are coloured outlined text that floats up.

### 11. Onboarding (arrow + 3 steps, no text walls)
1. Arrow to the throwing spot.
2. "Hold… release on the meter!" hint.
3. Arrow to the pen after the first catch.
4. Arrow to the shop when the first upgrade becomes affordable.

Completion flags are saved so returning players never see it again.

### 12. Social
- **Leaderboard** board in the hub: top $/s and most Legendaries.
- **Plots are visitable:** walk over and read other players' pen towers.
- No server-wide catch announcements at launch.

### 13. Monetization (balanced)
- **Passes:** 2x Money, Auto Throw, +10 Pen Slots, VIP.
- **Products:** Lucky Throw, 2x Luck (15 min), 2x Range training (15 min).
- **Starter pack:** one offer after the first session.
- **Free hooks:** codes, and a like + join-group chest.
- **No paywalled animals.** Free players can complete everything.

### 14. Audio
- Upbeat music from the free Roblox library.
- **Juicy sound effects:** throw whoosh, spin hum, catch impact, dice ticks, a reveal fanfare scaled by rarity, cash tick, button click and purchase. Audio is a big part of the anime feel.

### 15. Saving
- ProfileStore.
- **Offline earnings:** 50%, capped at 8 hours, with a "Welcome back" popup.

### 16. Art
- Voxel/Lego world with small studs and a palette per zone.
- **Canyon around each field (Snipe-style):** tall checkered cliff walls on both sides, with voxel trees, bushes, flowers and rocks, plus decorations and a palette per zone. The instance budget lives in Config.
- Voxel animals built in code, with a rarity glow.
- Tags on Rare+ only; they stack and fade. Text follows the UI style in §10.
- **Meter reach:** the meter never reaches past what your Range allows. Range is an abstract number that unlocks zone bands; the meter itself measures distance in studs.
- The boomerang is the one sleek, non-voxel object.

---

## Milestones (revised)

| # | Name | Contents |
|---|------|----------|
| M1 | Feel | Throw mode, timing meter, anime throw, field with sideways animals, voxel art, canyon decoration, full HUD layout with placeholders *(done Dec 7)* |
| M2 | Catch & collect | Catch reveal (dice during the flight, egg escalation, hatch, card, carried return), backpack/hotbar, pen, My Animals panel, $/s, cash, saving, offline earnings |
| M3 | Progression | Targets + Range, zone gates, all 3 zones + 21 animals, shop (boomerangs, targets, slots), Snipe-style floating "MAX RANGE" marker at your reach limit, locked zone bands shown darker with a lock icon |
| M4 | Retention | Index, Lucky Throw meter, daily quests, onboarding, leaderboard, audio |
| M5 | Money & launch | Passes, products, starter pack, codes, chest, thumbnails/icon, publish |
| U1 | Winter update | Snow zone + festive animals, about 1 week after launch |

**Target dates:** M2 Dec 8–9 · M3 Dec 10–11 · M4 Dec 12–13 · M5 Dec 14–15 · **Launch ~Dec 16** · Winter update ~Dec 23. That timing catches winter break, when kids play the most.
