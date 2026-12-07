# Working notes

## Status (2026-12-07): Milestone 1 round 2 done, ready for your playtest

GDD.md was updated first (§1–§6, §11, §12, §14), then steps 1–6.

### Done
- **Field + sideways animals:** each plot has a 96-stud-wide field with 48-stud zone bands (`Config.World`). Fields are 128 studs apart, with a 32-stud gap and brick walls between them.
  - `AnimalPath`: each animal walks a seeded row in its band, left ↔ right, turning at the walls (facing swings round toward the player). It makes 1–3 crossings, then despawns with a shrink.
  - Server and client run the same function.
- **Forgiving timing (tune after playtest):** `Throw.OutboundTimeMax = 0.8` (far-throw cap), `OutboundTimeMin = 0.35`, `Aim.HitRadius = 6.5`, walk speeds 3–6 studs/s (`Config.Rarities[*].Speed`).
- **Studs:** `WorldStyle.StudSize` is now 0.5 (was 2).
- **Rarity tags:** overlapping tags stack upward on screen. Tags fade to 0.8 transparency unless they're within 26 studs of you or 16 studs of your aim circle (`Config.AnimalStyle.Tag*`).
- **Steel Fang boomerang** (`BoomerangBuilder`): tapered dark-metal wedge blades, tapered neon edges, a glowing core, a point light and a cyan light trail. It's about 2.3 studs across.
  - Each tier's look is in `Config.Boomerangs`. The `Effect` field is the hook for fire/ice/lightning (add an entry to `EFFECTS` in `BoomerangBuilder`).
- **Throw mode:**
  - The pad + THROW label sit on the platform's front edge. Standing on it shows the THROW button (E).
  - The server (`ThrowModeService`) checks you're on your own spot, places you facing the field and locks walk/jump/turn. It sets `InThrowMode` and rejects throws outside throw mode.
  - The client (`ThrowModeController`) does a 1s swoop to over-the-shoulder, with the "THROW AN ANIMAL!" slam plus a small shake at 0.45s.
  - The red LEAVE button (Q) plays a 0.4s reverse swoop. Movement and touch controls are hidden while locked.
- **Anime throw** (`ThrowPose` replaces `ThrowSwing`):
  - Throwing stance for anyone in throw mode, a wind-up while you hold (local only), and a whip + follow-through on release (seen by everyone).
  - The boomerang sits in your hand in throw mode and is hidden while it's out.
  - Pose angles are in `Config.Pose`, timings in `Config.Feel`.
- **CatchFX:**
  - Release: camera push-in, white flash and radial white speed lines. The camera glides out after the boomerang.
  - Catch: impact frame (B/W high-contrast grade for 0.09s during the freeze), white flash, dark ink lines from the catch point, camera lunge and a heavy shake.

### Verified in Studio (solo playtest, PC)
- Field layout, walls between plots, band signs. Animals walk sideways and turn correctly (checked over full paths: never leave the walls, never face away).
- A predicted server throw caught a Chicken. A mouse throw in throw mode caught a Bunny, and the impact frame + flash fired.
- E → swoop + banner → locked (walk 0, jump 0, Scriptable camera) → Q → normal camera and movement back.
- Dying in throw mode resets the camera, controls and buttons. A throw sent outside throw mode is rejected (`NotInThrowMode`).
- Tag stacking (4 rare animals bunched: offsets 0 / 1.4 / 2.6 / 3.7 tag heights) and fading.
- No script errors. (The old `rbxassetid://203785492` warning is still there; it's not ours.)

### Not tested / known rough edges
- **Touch / device simulator:** not run this round. The THROW/LEAVE buttons are GUI buttons and hold-to-aim is unchanged, but check them on a phone.
- **Two clients side by side:** not run. Other players should see your stance, release whip and held boomerang, but not your wind-up.
- **R6 avatars:** `ThrowPose` only drives R15 joints. On R6 there's no stance or swing (the throw still works).
- **Tag stacks:** a tight cluster of rare animals stacks into a tall tower of tags.
- **Ground colour:** the Meadow band's greens are close to the surrounding ground. The walls mark the edges, but the band could stand out more.
- **Fields:** about 1,000 tiles + ground with stud textures. Watch performance on low-end phones.

### Playtest first
1. Throw mode: does the swoop + slam feel good at ~1.5s? Is the over-the-shoulder view right? Tune `Config.ThrowMode.Shoulder*` / `LookAhead`.
2. Timing: is leading sideways animals fair with 0.8s flights and HitRadius 6.5? Then speed animals up (`Config.Rarities[*].Speed`).
3. Juice: wind-up/whip snappiness (`Config.Pose`, `Feel.Whip*`), push-in, the impact frame (`Feel.Impact*`). Is the catch flash too white?
4. Steel Fang size and look in flight. Tag fading distances.

## UI restyle: built 2026-12-07, ready for your look

Built as approved below. `src/shared/UIStyle.luau` + `Config.UIStyle`; `Config.UI` and LuckiestGuy are gone; meter/button/banner colours moved into `Config.UIStyle`. Zone palettes lost the `Sign` board colour; `SignText` is now the zone colour (Meadow light green, Forest green, Savanna gold).

**Verified in Studio (solo, PC):** field with throw mode off (outlined zone signs and THROW spot label, no boards), red THROW pill + blue E key pill on the spot, throw mode with the POWER meter (gradient fill, POWER inside) and red LEAVE + blue Q pill, the white "THROW AN ANIMAL!" slam top-centre, and RARE (blue) / EPIC (purple) tags with stacking and fading intact. No script errors. Screenshots are in `assets/screenshots/ui-restyle/`.

**Not checked:** the press-shrink on a real touch device; LEGENDARY gold tag (none spawned during the test); badges, count pills, label/value text and pop-ups are in the module but nothing on screen uses them until the M2/M4 HUD.

**Things to look at:** the far zone signs (Savanna) are small at distance; the Forest sign green is close to the field greens. Tune `Config.Zones[*].Palette.SignText` and `WorldStyle.SignSize`.

### The approved note (for reference)

Locked by SCOPE.md §10 (UI style).

1. **What it looks like:** a shared `UIStyle` module that every screen uses.
   - **Text:** FredokaOne everywhere, white with a thick round-jointed black `UIStroke` (about 2.5–3px, scaled with text size), no shadow.
   - **Buttons:** pills (`UICorner`) with a lighter-to-darker vertical `UIGradient`, a darker border and a darker "bottom lip" frame a few px below for a 3D look. They shrink to about 0.94 when pressed.
2. **What changes on screen today:**
   - **THROW and LEAVE:** red primary pills. The key hint becomes a small blue secondary pill.
   - **POWER meter:** a dark rounded track with a black stroke, a bright green → yellow → red gradient fill, and white outlined text inside.
   - **"THROW AN ANIMAL!":** big white text with a heavy black outline, top-centre, keeping the slam.
3. **World text:** zone signs and rarity tags lose their boards and chips. Signs become zone-coloured outlined text. Rarity tags become outlined text: RARE blue, EPIC purple, LEGENDARY gold, and nothing on Common or Uncommon. Tag stacking and fading stay as they are. The spot label gets the same treatment.
4. **What Snipe does:** the standard Roblox simulator look. We match its feel using Roblox built-ins only (UICorner, UIGradient, UIStroke, frames), with no images or icons copied from Snipe.
5. **Where we differ:** the anime banner keeps its slam-in, and badge icons are simple shapes or emoji until we have our own art.
6. **Config values:** a new `Config.UIStyle` holding:
   - **Text:** the font, outline thickness and its ratio to text size, and text colours.
   - **Buttons:** colour stops for red primary and blue secondary, the lip offset, the press scale and corner radius.
   - **Bars:** track colour and fill gradient stops.
   - **World text:** outline thickness.

   The current `Config.UI` and `Config.Meter` colours move into it, and `HeadingFont` (LuckiestGuy) is removed.
7. **Built now vs later:** now, the style module plus restyling what exists (THROW, LEAVE, POWER meter, banner, zone signs, rarity tags, the spot label). The label/value RichText (label white, value coloured, e.g. `RANGE: 725K` with the value in red), gradient badges with an icon overlapping the left edge, small dark count pills and float-up pop-ups go into the module now but are first used by the M2/M4 HUD.
8. **Docs:** GDD §14's UI line gets replaced with this style. Align GDD with SCOPE's new meter-reach wording in the same commit.
9. **Verify:** playtest and screenshot the field with throw mode off, throw mode with the meter, and a rare tag, then commit and push.

## Tooling gotchas
- Studio's command context (`execute_luau`) gets **fresh module instances**: requiring a controller there does not return the running game's copy. To test controller code, call its `start()` on the fresh copy.
- The `user_mouse_input` tool takes screen coordinates that exclude the top-bar inset, i.e. `camera:WorldToScreenPoint`. `mouseButtonUp` needs a position in the same call.
- In the device simulator, simulated clicks arrive as `Touch` input. Set the device in Edit mode before pressing Play, and set orientation only after a device is active.
- A freshly uploaded image can take a few seconds to appear in a playtest. Check with `ContentProvider:PreloadAsync`.
- `screen_capture` with `camera_position` works in Play for close-ups.
