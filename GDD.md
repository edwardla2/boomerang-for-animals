# Boomerang For Animals — Game Design Doc

**One line:** Throw a boomerang across a field of animals walking side to side. It curves out, grabs one, and flies back carrying it. Animals sit in your pen making money every second. Spend it to throw farther and catch rarer animals.

**Locked scope:** [SCOPE.md](SCOPE.md) holds the locked decisions. This doc holds the details and numbers; if the two ever disagree, SCOPE.md wins until this doc is fixed.

**Reference game:** Snipe For Animals (same structure: field → pen → $/sec → range gates → new zones). When something isn't specified, do what Snipe does. **Where we deliberately differ:** a boomerang instead of a gun, a bouncing timing meter for distance, an over-the-shoulder anime-style throw, and animals that cross sideways through horizontal zone bands. **Our twist:** the boomerang *returns with the animal*. That return trip is the identity of the game, so it must feel great.

**Ship target:** launch around **Dec 16**, with a Winter update about a week later (§12). That timing catches winter break.

**Currency:** cash is the only in-game currency; Robux covers premium items.

---

## 1. Core loop

0. **Step up**: stand on the throwing spot at the front of your plot and press THROW to enter throw mode (§1c).
1. **Aim + time**: press and hold to aim; a timing meter bounces while you hold. Release to throw at the meter's current distance (§1a).
2. **Catch**: the boomerang flies to the target point. If an animal is there when it arrives, it's caught.
3. **Catch reveal** (§5): dice luck roll during the flight → egg escalation (size, mutation) → hatch + reveal card.
4. **Return**: the boomerang flies back carrying the animal.
5. **Collect**: the animal goes into your backpack; carry it into your pen tower (or use EQUIP BEST).
6. **Earn**: animals in your pen tower generate $/sec.
7. **Upgrade**: better boomerangs, targets, more pen cubes → more Range → unlock the next zone band → rarer animals.

### 1a. Throw mechanic (aim + timing meter)

- **Only in throw mode** (§1c). Outside it, pressing does nothing special and you walk around normally.
- **Hold to aim.** Pressing and holding (mouse or finger) enters aim mode. The aim direction follows the pointer and picks **where across the field** you throw; the target stays inside your own field.
- **Bouncing timing meter.** While you hold, a meter sweeps 0 → max → 0 → max continuously (ping-pong). It is a big, chunky vertical bar on the left side of the screen, readable on a phone. Sweep speed and easing shape live in Config (one sweep ≈ 1.2s).
- **Target circle.** A circle on the ground marks the target. It slides in and out along the aim direction in sync with the meter, in real time.
- **Release throws** at the meter's current distance. The meter picks **how far**, and so which band (zone) you hit. The meter measures distance in studs, and it never reaches past what your Range allows: in M1 its max is the far edge of the Meadow band; once Range exists (M3), Range (an abstract number that unlocks zone bands) sets how far it can reach (§3).
- **Timing is the skill.** Animals cross the field sideways, so you aim at a spot in their path and release so the boomerang arrives as they cross it.
- **Catching:** catch only at the target point at the boomerang's arrival time: the animal nearest the target within the hit radius. The server validates the target and decides the catch, rewinding up to 250 ms for lag.
- **Character:** holds a wind-up pose while you aim, and snaps through a throw on release (§1b). The meter is screen UI, not on the character.

### 1b. Throw + catch juice (anime style)

Code-driven poses are fine; they must be snappy and exaggerated. Every timing lives in `Config.Feel`.

- **Wind-up (holding):** the character pulls into an exaggerated wind-up pose (throwing arm cocked back, body twisted).
- **Release:** the arm whips through, the camera does a quick push-in, a flash pops, radial speed lines burst, and the camera follows the boomerang outward.
- **Catch: impact frame.** A brief freeze, a high-contrast flash frame and a screen shake, then the boomerang returns carrying the animal.
- **Miss:** the boomerang returns empty; no impact frame.
- **After the return:** the catch reveal (§5).

### 1c. Throw mode

- **Throwing spot:** a marked pad at the front of each plot, facing the field. Only the plot's owner can use it.
- **Prompt:** standing on the spot shows a big **THROW** prompt: a chunky button on mobile, a key on PC (shown on the button).
- **Entry cinematic (~1.5s):** the camera swoops to an over-the-shoulder view behind the character, the character takes a throwing stance, and **"THROW AN ANIMAL!"** slams onto the screen in the outlined cartoon font.
- **Locked in:** in throw mode the character can't walk or jump. The camera stays over the shoulder, looking out over the field.
- **Leave:** a big red **LEAVE** button (also a key on PC) plays a quick reverse swoop back to the normal camera and frees the character.
- **Server:** the server puts the player into and out of throw mode (checks they are on their own spot, locks movement) and only accepts throws from players in throw mode.

## 2. World layout

- **Server size:** 6 players.
- **Each player owns a plot** (pen + throwing platform) with **their own wide, open field** in front of it. Fields sit side by side with a clear gap and a divider between them, so neighbouring fields never overlap. No stealing, no fighting over animals.
- **Field:** much wider than a lane (about 100 studs across). Each zone is a **horizontal band** across the field at its own distance, with its own colour palette.
- **Animal movement:** each animal walks **sideways** (left ↔ right) along a row inside its band, turning around at the field edges, then despawns after a few crossings. Animals never walk toward the player. Paths are deterministic from a seed, so server and clients agree on where every animal is.
- **Throwing platform:** at the front of the plot, facing the field, with the throwing spot (§1c) on its front edge and the target stand (§7) beside the spot.

## 3. Zones

The field's size is fixed. **Range** is an abstract number that gates the zone bands. The meter itself measures distance in studs and never reaches past what your Range allows (so neither does the target circle). The gate sign of the next locked band shows progress, e.g. `FOREST 640 / 1,000`.

| # | Zone | Range needed | Notes |
|---|------|--------------|-------|
| 1 | Meadow | 0 | Start zone |
| 2 | Forest | 1,000 | |
| 3 | Savanna | 25,000 | **Launch content ends here** |
| 4 | Winter (Snow) | 500,000 | **Winter update (U1)**, about a week after launch, with festive animals |
| 5 | Jungle | 10,000,000 | Later update |

Each band is about 48 studs deep and spans the full field width. A sign at the near edge of each band shows `FOREST 640 / 1,000`.

## 4. Animals (launch: 21, 7 per zone)

Rarity spawn weights per zone: Common 60%, Uncommon 25%, Rare 10%, Epic 4%, Legendary 1%.

| Zone | Common | Common | Uncommon | Uncommon | Rare | Epic | Legendary |
|------|--------|--------|----------|----------|------|------|-----------|
| Meadow | Bunny $1/s | Chicken $2/s | Sheep $5/s | Pig $7/s | Fox $15/s | Owl $40/s | Golden Deer $150/s |
| Forest | Squirrel $30/s | Hedgehog $45/s | Raccoon $100/s | Wolf $140/s | Bear $350/s | Moose $900/s | Spirit Stag $3K/s |
| Savanna | Meerkat $600/s | Zebra $900/s | Gazelle $2K/s | Hyena $2.8K/s | Giraffe $7K/s | Lion $18K/s | Sun Elephant $60K/s |

- Rarer animals move faster. Walk speeds live in `Config.Rarities` (currently slow, 3–6 studs/s, to keep timing forgiving; tuned after playtests).
- Rarity glow: Uncommon green, Rare blue, Epic purple, Legendary gold with particles.
- Rarity tag: Rare and above float a chunky tag (**RARE** / **EPIC** / **LEGENDARY**) in the rarity colour, with the animal's name. Commons and Uncommons show no name or tag (Uncommons keep their green glow).
  - **No pile-ups:** tags that would overlap on screen stack upward so each stays readable.
  - **Fade by focus:** tags on far animals are faded until they're in your aim area (near the target circle while aiming); nearby animals' tags stay fully visible.
- Every animal is a voxel model built from cubes (§14).
- No server-wide catch or spawn announcements at launch.

## 5. Catch reveal: dice in flight, egg escalation, hatch (Snipe-style, full)

The flow follows the Snipe frames in `assets/reference/snipe/` (REFERENCE.md phases 4–8). It plays only for the thrower and only on a catch; misses keep the fast flight.

1. **Flight + dice:** the thrower's view slows the boomerang to about 4s, the camera chases it, the screen dims and white spiral trails wrap the path. 5 golden voxel d6 tumble in one at a time. Each pops `xP` (its pips) into the top `🍀 Luck xN 🍀` counter, which rolls up. The total slams in huge and rainbow, then shrinks back. Zone pills fade in and out as the boomerang crosses each band.
2. **Egg escalation:** a voxel egg with light rays appears at the hit spot under `[1 in N]` (N = the animal's odds in its zone × size odds × mutation odds). It climbs a tier every ~1.5s, through each size up to the one rolled (BIG / LARGE / HUGE / GIANT, each word in its colour), then the mutation. Each step grows or re-skins the egg and punches the camera in.
3. **Hatch + card:** the egg bursts and the animal appears. The name types in letter by letter, followed by the rarity word, the mutation tag, `+$X/s`, the size word, confetti and TAP TO CONTINUE. A tap fast-forwards the current step.
4. **Return:** the boomerang flies home carrying the animal, which goes into the backpack/hotbar. Others see the boomerang hover at the catch spot until the reveal ends. The server holds your next throw until then (with a timeout).

**Luck:** Luck = the product of the 5 dice (x1 to x7,776). Every non-Normal size and mutation chance is multiplied by `luck^Luck.Exponent` (0.3: x864 ≈ ×7.6), then renormalised so Normal takes the rest.

**Mutations**

| Mutation | Base chance | Income multiplier | Look |
|----------|-------------|-------------------|------|
| Normal | rest | x1 | — |
| Gold | 5% | x2 | gold texture |
| Diamond | 1% | x4 | cyan sparkle |
| Rainbow | 0.1% | x10 | animated rainbow |

**Sizes**

| Size | Chance | Income | Scale |
|------|--------|--------|-------|
| Normal | 65% | x1 | 1.0 |
| Big | 20% | x1.25 | 1.15 |
| Large | 10% | x1.5 | 1.3 |
| Huge | 4.5% | x3 | 1.7 |
| Giant | 0.5% | x10 | 2.3 |

## 6. Boomerangs (shop)

| Boomerang | Price | Training gain | Throw cooldown | Special |
|-----------|-------|---------------|----------------|---------|
| Steel Fang | starter | x1 | 1.2s | — |
| Wooden | $500 | x2 | 1.1s | — |
| Bone | $5K | x4 | 1.0s | — |
| Steel | $50K | x8 | 0.9s | — |
| Golden | $500K | x16 | 0.8s | +10% luck |
| Crystal | $5M | x32 | 0.7s | 10% chance to catch 2 animals |

**Look:** every boomerang is small (about arm's length) and sleek: a sharp, thin shape, not a toy. Each tier defines its own look in Config (body colour/material, glowing edge colour, trail colour, optional effect). The starter, **Steel Fang**, is a dark metal body with glowing neon edges and a bright light trail while it spins. Later tiers get elemental looks (fire, ice, lightning) through the same per-tier look definition.

## 7. Range via targets

- A **target stand** sits beside the throwing spot. In throw mode you can aim at the targets instead of animals.
- Each hit gives Range = `target tier × boomerang multiplier`.
- Better targets are bought in the shop: Straw ($0, +1), Wood ($1K, +5), Stone ($20K, +25), Iron ($400K, +125), Gold ($8M, +600).
- Throwing at targets uses the same throw-and-return animation, so it should still feel good.

## 8. Pen: lattice tower + My Animals

- A **lattice tower** of stacked open voxel cubes stands in the pen behind the throwing platform. Each placed animal sits in a cube with a floating green `$X/s` label.
- Start with **6 cubes**. Each extra cube costs `500 × 1.6^(cubes bought)`, bought at the **capacity sign** (wooden board, `🐾 6 > 7`, red price pill).
- Caught animals go to the **backpack** and show in the **hotbar** (slot 1 = boomerang, slots 2–4 = animals). Carry one into the pen and tap PLACE; with no free cube a red **`Pen full!`** banner shows.
- **My Animals panel** (blue paw tab on the right edge): `ON YOUR PLOT n/cap` cards (icon, mutation tag, name in rarity colour, size, `$X/s`, PICK UP / SELL), `BACKPACK n` cards (EQUIP / SELL), and **EQUIP BEST** at the bottom (fills the tower with your highest earners). An animal sells for 60× its $/s.

### 8a. Lucky Throw meter
- **Every 15 throws**, the next throw is a Lucky Throw with **x5 luck**.
- The counter sits top-right (like Snipe's "Lucky Snipe"). A developer product fills it instantly.

### 8b. Index (collection book)
- Index button on the left. A grid per zone shows every animal (a silhouette until caught) and which mutations you've found.
- **Completing a zone's set** gives a permanent **+10% cash** bonus.

### 8c. Daily quests
- 3 per day from a pool: catch N animals, catch a Rare+, hit targets N times, earn $X.
- Rewards: cash scaled to your income, plus a Lucky Throw charge. They reset at 00:00 UTC.

### 8d. Shop
- Tabs: **Boomerangs** (§6), **Targets** (§7), **Pen slots** (§8), **Passes**, **Boosts** (§10).
- The codes box sits at the bottom of the shop.

### 8e. HUD (Snipe-style layout)
- **Left:** big Shop, Index and Quests buttons.
- **Bottom-left:** cash, $/s and Range.
- **Top-right:** Lucky Throw counter.
- **In throw mode:** the zone gate progress bar.

### 8f. Onboarding (arrow + 3 steps, no text walls)
1. Arrow to the throwing spot.
2. "Hold… release on the meter!" hint.
3. Arrow to the pen after the first catch.
4. Arrow to the shop when the first upgrade becomes affordable.

Completion flags are saved, so returning players never see it again.

### 8g. Social
- A **leaderboard** board in the hub: top $/s and most Legendaries.
- **Plots are visitable:** walk over and read other players' pen towers.

## 9. Economy rules

- Income ticks every 1s on the server.
- **Offline earnings:** 50% of $/s, capped at 8 hours, shown in a "Welcome back! +$X" popup.
- Number format: 1.2K, 3.4M, 5.6B.
- **Rebirth:** post-launch.

## 10. Monetization (balanced)

**No paywalled animals:** free players can complete everything.

**Gamepasses (one-time)**
- 2x Money: ~199 R$
- Auto Throw (throws automatically at the best reachable animal): ~149 R$
- +10 Pen Slots: ~299 R$
- VIP (1.5x luck, chat tag, gold name): ~399 R$

**Developer products (repeatable)**
- Lucky Throw (fills the Lucky Throw meter instantly, §8a): ~49 R$
- 2x Luck, 15 min: ~99 R$
- 2x Range training, 15 min: ~79 R$

**Starter pack:** one offer after the first session.

**Free hooks**
- Codes box at the bottom of the shop (launch codes give 2x Money or 2x Training for 5 min). A new code each time the game hits a like milestone.
- Free chest: like the game + join the group → 2x Money for 15 min.

### 10a. Audio
- Upbeat music from the free Roblox library.
- **Juicy sound effects:** throw whoosh, spin hum, catch impact, dice ticks, a reveal fanfare scaled by rarity, cash tick, button click and purchase. Audio is a big part of the anime feel.

## 11. Tech architecture

**Rule #1: the server decides everything that matters.** Client sends intent; server validates and decides.

- **Throw mode:** client sends `ThrowMode(wantsIn)` → server checks the player is on their own throwing spot, places them on it facing the field and locks movement (or unlocks on leave, death or reset).
- **Throw flow:** client sends `ThrowRequest(targetPoint, throwTime)` → server checks the player is in throw mode, cooldown, ownership, and that the target is in the player's field within their reach → at the boomerang's arrival time the server picks the animal nearest the target within the hit radius (rewinding up to 250 ms for lag) → server removes it from the field, rolls dice luck, mutation and size, adds to inventory → server tells all clients to play the throw/return animation with that result. The timing meter is client-only presentation: any distance inside your reach is a legal target, so the server doesn't need to check meter timing.
- **Saves:** ProfileStore (session-locked). Never raw DataStore calls scattered around.
- **Config:** every number in this doc lives in one shared `Config` module. No magic numbers in services.
- **Purchases:** `ProcessReceipt` handled in one MonetizationService, idempotent.

**Services (server):** DataService, LaneService (per-player field spawning), ThrowModeService (throw spot + movement lock), ThrowService (throws), PenService (income tick, offline earnings), ShopService, TrainingService, MonetizationService, CodesService.
**Controllers (client):** ThrowModeController (spot prompt, entry/leave cinematic, over-the-shoulder camera, LEAVE), AimController (hold-to-aim input, timing meter UI, target circle), ThrowController (boomerang flights), ThrowPose (stance, wind-up, release), CatchFX (camera push-in/follow, impact frame, flash, speed lines, shake), AnimalRenderer (incl. tag stacking/fading), UIController.

**Platforms:** mobile first. Big hold-to-aim, readable UI, works on small phones.

## 12. Milestones

After each milestone the user playtests and records a clip before the next one starts (SCOPE.md process rule).

| # | Name | Contents | Target |
|---|------|----------|--------|
| M1 | Feel | Throw mode (§1c), timing meter, anime throw (§1b), field with sideways animals, voxel art (§14), sleek starter boomerang (§6) | **done Dec 7** (throwing and catching is fun with zero progression) |
| M2 | Catch & collect | Catch reveal (§5: dice in flight, egg escalation, hatch, card, carried return), backpack/hotbar, lattice pen + My Animals (§8), $/s, cash, saving, offline earnings | Dec 8–9 |
| M3 | Progression | Targets + Range (§7), zone gates, all 3 zones + 21 animals, shop (boomerangs, targets, slots), floating "MAX RANGE" marker at the reach limit (Snipe-style), locked bands darker with a lock icon | Dec 10–11 |
| M4 | Retention | Index, Lucky Throw meter, daily quests, onboarding, leaderboard, audio (§8a–8g, §10a); the HUD layout moved to M1 (SCOPE §10) | Dec 12–13 |
| M5 | Money & launch | Passes, products, starter pack, codes, chest, thumbnails/icon, publish (§10) | Dec 14–15, **launch ~Dec 16** |
| U1 | Winter update | Snow zone + festive animals | ~Dec 23 |

## 13. After launch

- Watch: day-1 retention, average session length, thumbnail click-through rate.
- Ads: ~$35 test campaign after the first-minute problems are fixed; scale only if retention holds.
- Clips of rare catches on TikTok / Shorts daily.
- First update: the Winter/Snow zone (U1). After that, weekly: new zone, new animals, or an event.

## 14. Art style: voxel / Lego

The look is blocky toy bricks, in the same family as Snipe For Animals.

- **Blocks:** studded block textures on top faces; everything reads as stacked bricks. Studs are small (about half a stud each): a fine texture, not big bumps.
- **Ground:** checkerboard tiles (two shades per zone band).
- **Colour:** very saturated. Each zone has its own palette (ground pair, rails, signs, props): Meadow bright greens, Forest deep greens and browns, Savanna yellows and oranges.
- **Animals:** voxel models built from cubes in code. One module builds each animal from a small block layout (offsets, sizes, colour keys) plus a palette; no mesh assets. Rarity shows as a floating tag (§4).
- **Boomerang:** the exception to the voxel look: small, sleek and sharp, dark metal with neon edges and a light trail (§6).
- **UI:** the standard Roblox simulator look (SCOPE §10), built from Roblox built-ins only through one shared `UIStyle` module (`Config.UIStyle`):
  - **Text:** FredokaOne everywhere, white with a thick round-jointed black outline (about 2.5–3px, scaled with text size), no shadow. Label/value pairs: label white, value coloured (`RANGE: 725K`, value red).
  - **Buttons:** pills with a light-to-dark vertical gradient, a darker border and a darker bottom lip for a 3D look; they shrink to about 0.94 when pressed. Primary red, small secondary blue (e.g. key hints).
  - **Progress bars** (POWER meter, zone progress): dark rounded track, black stroke, bright green → yellow → red gradient fill, white outlined text inside.
  - **Badges:** gradient pills with an icon overlapping the left edge; small dark pills for counts. **Pop-ups:** coloured outlined text that floats up.
  - **World text** (zone signs, rarity tags, spot label): coloured outlined text only, no boards. RARE blue, EPIC purple, LEGENDARY gold; nothing on Common/Uncommon.
