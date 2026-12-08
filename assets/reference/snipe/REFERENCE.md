# Snipe For Animals: reference breakdown

This is a frame-by-frame breakdown of the user's gameplay recordings (Dec 7). **We replicate this flow and feel with our boomerang mechanic.** Images are named `NN-tXs.jpg` (X = seconds into the clip); `hud-clip1-*` frames come from the earlier clip.
Rule: match the *structure, timing and juice*. Build all art, icons and models ourselves; never copy Snipe's assets.

---

## Phase 0: The hub / plot (t0–5s) · `01`–`03`
- Bright voxel world. Christmas decorations (lit pine trees, snowmen, presents) are an *event* layer on top of the base world.
- **Training dummy** on a dark pedestal with a glowing white dashed ring on the ground around it. Shooting it pops floating text like `+5K 🎯 / shot` (the Range gain).
- **NPCs with nametags:**
  - "Yeti: Roll Frost on your animals" (mutation reroll)
  - "Bounty Hunter: Daily Quests"
  - A "Gun Shop" stall
  - A swirling portal on the left
- **Upgrade signs** are wooden sign boards on the ground with big outlined text and a red price pill: `FIRE > SAMURAI $250B` (next gun) and `🐾 14 > 16 $30T` (pen capacity). You walk up to them to buy.
- **HUD:**
  - Left: Shop and Index buttons (icon on top, label underneath).
  - Bottom-left: Range (red, with a crosshair icon and a settings cog) and cash (green, with a cash icon).
  - Top-right: purple LUCKY SNIPE badge with a clover, count pill and blue DETAILS button.
  - Bottom-right: event timer "❄ BLIZZARD IN 14:01".
  - Bottom-centre: hotbar slots (1 = gun, 2 = carried animal).

## Phase 1: Entering the shot (t5–8s) · `03`–`04`
- The player stands on a **golden studded ledge** at the edge of the plot.
- **Transition:** the camera tilts up into the sky, the weapon flips and spins upward with a blue glow, then a quick cut to black.
- Total ~2s. This is the "entering the zone" moment.

## Phase 2: Aiming (t8–19s) · `05`–`07`
- **Scope view:** a circular lens with thin black crosshairs, black screen outside the circle, and `SHOOT AN ANIMAL!` big at the top (white, thick black outline).
- **Left side:** vertical red range slider between W (top) and S (bottom) key icons. A crosshair marker on the bar shows the current distance. Pushing W **flies the view down the canyon** through the zones (meadow → yellow → teal ocean → deep sea).
- **In the world:** a floating red `🎯 MAX RANGE` marker sits at your reach limit. Animals only show **rarity tags** (EPIC purple, LEGENDARY gold, MYTHIC pink/red); no names.
- **The canyon:** tall checkered cliff walls on both sides with cave arches, palm trees and coral. Each zone is a different colour.
- The player hovers over animals for ~10s choosing a target.

## Phase 3: The shot (t19s) · `08`
- **Third-person release frame:** the camera cuts to behind the character firing, with a giant white starburst / anime impact flash from the muzzle. Held for ~0.3s.

## Phase 4: Flight + dice luck roll (t20–24s) · `09`–`13`
This happens **during** the projectile flight. It isn't a separate screen.
- The camera rides behind the projectile. The screen is **dimmed** and a big **white swirl / wind vortex** wraps around the path.
- Top-centre: `🍀 Luck x1 🍀`.
- **5 golden dice tumble in** one at a time (big 3D dice spinning toward the camera), then land in a row at the bottom-middle.
- Each landed die pops a **multiplier** (`x6`, `x2`, `x4`…) that flies up into the Luck counter. The counter **rolls up** live: x1 → x6 → x108 → **x864**.
- The final total slams in **huge and rainbow-gradient** (`x864`) mid-screen with sparkles, then shrinks back into the top badge.
- After the dice, the flight continues and **zone name pills** fade in and out as it passes each zone (`Forest`, `Ocean`, `Deep Sea`). A white slash / speed line trails the projectile and the camera banks through the canyon. Total ~4s.

## Phase 5: Hit + escalating reveal (t24–37s) · `13`–`20`
The suspense part. The animal is hidden inside a **mystery voxel egg** whose rarity keeps climbing:
1. The egg appears at the hit spot with **light rays behind it** and sparkles. Text above reads `[1 in 12]` (bracketed, yellow/white, black outline). Under it sits a size word.
2. It **re-rolls upward** in steps every ~1.5–2s. Each step changes the egg's pattern and colour, punches the camera in, and pops a callout word on the side:
   - `[1 in 48]` + `BIG!` / `BIG` (green)
   - `[1 in 120]` + `LARGE` (blue)
   - `[1 in 420]` + `HUGE` (purple)
3. The in-world `MAX RANGE` text is visible, tilted, in the background.
4. **Hatch:** the egg bursts and the animal appears (a huge voxel Sea King), still with rays behind it.
5. **Reveal card:**
   - The name **types in letter by letter** (`SEA KIN` → `SEA KING`), big white outlined text.
   - Under the name: rarity word (`Mythic`, red).
   - At the bottom: `+$84M/s` in green and the size `HUGE` in big purple.
   - **Confetti** falls (yellow/orange squares).
   - `CLICK TO CONTINUE` at the very bottom.
- Total ~12s for a Mythic. (Assumption: commons resolve faster with fewer steps.)

## Phase 6: Back to the plot (t37–39s) · `21`
- Click → the camera returns to the plot. The caught animal is now an item in **hotbar slot 2** (icon + `$84M/s`). You **carry it** to your pen.

## Phase 7: The pen (t39–44s) · `22`–`23`
- The plot has a **tall lattice/grid display tower** (stacked open cubes) holding many big voxel animals. Each one has a floating `$X/s` label (e.g. `$93M/s`, `$3.52M/s`).
- Trying to place an animal when the pen is at capacity shows a red banner: **`Pen full!`**
- **Capacity upgrade sign** next to it: `🐾 14 > 16` with a red `$30T` button.

## Phase 8: "My Animals" panel (t44–52s) · `24`–`26`
- A **`>` tab** on the left edge opens a panel on the right side of the screen: yellow header **`My Animals`**.
- `ON YOUR PLOT 14/14`, then a scrolling list of cards. Each card shows:
  - an animal **icon** in a rarity-coloured square;
  - a **mutation** tag above the name (`GOLD`, `RUBY`, `RAINBOW`, `SILVER`);
  - the **name** in rarity colour, then the **size** (`BIG` / `LARGE` / `HUGE`) and **`$X/s`** in green;
  - **`PICK UP`** (blue) and **`SELL`** (red) buttons.
- `BACKPACK 1` section: carried animals with **`EQUIP`** (green) / **`SELL`**.
- A big green **`EQUIP BEST`** button pinned at the bottom.
- A green `x2 MONEY` boost badge with a timer shows top-centre while it's active.

---

## How this maps to our game

| Snipe | Ours |
|---|---|
| Golden ledge → sky tilt → black → scope | Throwing pad → swoop → over-the-shoulder throw mode *(done)* |
| W/S range slider | Bouncing timing meter *(done)* |
| Muzzle starburst | Release flash + speed lines *(done, make it bigger)* |
| Camera rides bullet + dice roll during flight + zone pills | Camera rides **boomerang** + **same dice roll during flight** + zone pills |
| Mystery egg escalating `[1 in N]` + size words → hatch → reveal card | **Same.** Size words: BIG / LARGE / HUGE / GIANT |
| Animal returns as a hotbar item you carry to the pen | Boomerang **flies back carrying the egg/animal** (our twist), then it's in your backpack/hotbar |
| Lattice pen tower with `$/s` labels, `Pen full!`, `14 > 16` sign | Pedestals or a lattice tower with `$/s` labels, `Pen full!`, capacity sign |
| My Animals panel (Pick up / Sell / Equip / Equip Best) | **Same** |
| Training dummy `+5K / shot` | Target stand `+N Range / hit` (M3) |
| Yeti mutation reroll, Bounty Hunter quests, Gun Shop stall | Post-launch / M4 equivalents |
