# Working notes

## Polish round ("make it look like a real game"), started 2026-12-08

The user playtested M2: every system works, but it looks like a prototype. Compare everything against `assets/reference/snipe/`. Do one commit per step and take screenshots at each step (`assets/screenshots/polish/NN-*`).

### Checklist (resume here)
- [x] 0. Look & feel note approved 2026-12-08 (A yes, B yes, C yes)
- [x] 1. Lighting: `Config.Lighting`, applied in `WorldBuilder.applyLighting`; Future set in `default.project.json` (the place shows Roblox's unified-lighting migration flag; scripts can't read Technology). Before/after: `assets/screenshots/polish/05-lighting-before-after.jpg`
- [x] 2a. Owl, code-built: `VoxelSculpt` (ellipsoids + paint rules on a 20×27×16 grid, greedy merge, hidden cells filled) in `VoxelArt.Animals.Owl`: 366 parts. Field version `VoxelArt.Field.Owl` (2× downsample, eyes/beak kept): 95 parts, used by `AnimalRenderer`.
- [x] 2b. Owl, `generate_mesh` (asset 137246614250805, one textured MeshPart). The prompt word "Lego" fails moderation; leave it out. Comparison object is `Workspace.OwlCompare` in Studio only (not saved to src/; delete after the pick).
- [x] 2. User picked (a), but said the dense sculpt Owl was "a dark brown lump". **The Fox is the quality bar for every animal:** a few chunky blocks, flat bright colours, a big cute face, a clear silhouette. The sculpt approach (VoxelSculpt, field LOD) was removed.
- [x] 2c. Owl v2, Fox-style: tan body, white belly, cream face plate, big white-and-black eyes with shine, blush, orange beak and feet, ear tufts. 25 parts. `polish/09-owl-v2-next-to-fox.jpg`. **STOP: waiting for the user's OK before the other 6 Meadow animals.**
- [x] Fix: Studio test owls (`Workspace.OwlCompare`) deleted and the place saved (v18).
- [x] Fix: reveal camera clear view. `RevealOcclusion` fades (LocalTransparencyModifier, local only) any part between the camera and the subject or around the camera (own segment-vs-box test; most world parts have CanQuery off). The chase camera is clamped inside the field width (`Reveal.ChaseEdgeInset`). Settings are in `Config.Reveal.Occlusion`. Staged test: `polish/10-occlusion-before.jpg` / `11-occlusion-after.jpg`, about 12 ms to collect parts at reveal start and 0.4 ms per frame. **A full live catch reveal is not yet verified.**
- [x] Fix: lighting pushed further (saturation 0.55, contrast 0.2, bloom 0.8 / threshold 0.9, atmosphere density 0.12)., then build all 7 Meadow animals that way
- [x] Owl v2 approved 2026-12-08. Tan made paler (rgb 238,186,132) so it doesn't read as Gold mutation / Golden Deer.
- [x] 2d. All 7 Meadow animals rebuilt to the Fox/Owl bar with shared `eyes()` / `blush()` / `withFace()` helpers in `VoxelArt`: big heads, big white-and-black eyes with shine, blush. Fox keeps its silhouette, but its small dot eyes became the shared big eyes so the set matches. Bunny warm grey, Sheep peach face under a wool fringe, Pig, Chicken, Golden Deer with cream back spots. Lineup: `polish/12-meadow-lineup.jpg` (that shot has the Bunny's previous, bluer grey; the fur was warmed to rgb 200,184,176 afterwards, and Studio closed before the re-shoot).
- [x] Lineup re-shoot (warmer Bunny) not taken: `screen_capture` hangs in both Edit and Play since Studio was reopened (cancelled after 2 min each, per the user's rule). The terminal has no macOS Screen Recording permission, so `screencapture` can't stand in.
- [x] 3. Reveal punch (no screenshot, see above; checked with a scripted reveal on the client):
  - `Config.RevealPacing`: the tier is the best of rarity, size and mutation (Huge/Large→Rare, Big→Uncommon, Giant→Epic; Gold→Rare, Diamond→Epic, Rainbow→Legendary). Flight 1.5 / 2.2 / 3.2 / 4 / 4.6s; Common rolls the dice together; Common/Uncommon cards close by themselves after ~1s.
  - Dice: real 3D gold dice in the world (`Config.RevealLook.Die*`): bevelled gold slabs over a darker core, flush pips; they fly in from deep mid-screen, spinning, thud (scale pop) into a row at 66% height, each square to the camera. Verified: 5 dice in a row 114 px apart on a 1464×711 view, each showing its rolled face. Fixed an old bug on the way: the M2 viewport dice showed the opposite face (FACE_TURN was inverted).
  - Dim: a dark shell round the camera (`DimShell*`) instead of the screen overlay, so the dice inside it stay bright.
  - Vortex: 5 spiral Beams from the boomerang back past the camera, on top of the trails; the chase camera banks ±7° and kicks its FOV at the start.
  - Egg: stripes (rows 3–4, 8–9) in the second zone colour, which take the size colour as it climbs; accent spots; stud texture on every exposed top face (106 of 366 voxels). Side callouts `BIG!` / `LARGE!` / `HUGE!` / `GOLD!` slam in on alternating sides on each step.
  - Not yet seen on screen: the look of the dice, shell, beams and callouts. Needs a real catch in a playtest.
- [x] 4. Visible return (`Config.Return`; no screenshot, capture still hangs):
  - After the card the camera swoops (0.55s) to a wide view 9 studs further back and 4 higher than the throw camera (FOV +10). It holds until the boomerang lands, then settles into the throw camera in 0.45s. Fallback: it stops waiting after 5s.
  - The carried return is slower so the animal is readable under the boomerang: `Throw.CarryReturnTimeMultiplier` 1.15 → 1.8, plus `CarryReturnMinSeconds` 1.1. It now takes 1.1–1.44s (was 0.4–0.9s); empty returns are unchanged.
  - Landing: `CatchFX.land` makes a glowing flash ball and a point light in the hand, with a tiny shake. The HUD comes back at the landing, so the hotbar pop is visible.
  - Hotbar: a newly caught backpack animal takes the first animal slot and bounces in (scale 0.2 → 1, Back easing) with its outline flashing yellow. After that, the usual order applies (carried first, then by income).
  - Checked with scripts. Not checked: a real catch end to end (needs a live throw that hits a moving animal).
- [ ] 5. Pen tower + plot decor. **Code done and pushed, NOT yet run in Studio:** Studio reloaded and Rojo didn't reconnect, and Studio's HTTP allowlist blocks pulling from the Rojo server. Next: the user clicks Connect, then playtest and check the tower and decor.
  - Tower: 3 wide × 2 deep per level (`Pen.Depth` is now used), 9-stud cubes, `AnimalFit` 0.85, 1-stud orange posts + cream studded beams, studded floors, a cross lattice on the back and sides (front open). It sits `Pen.TowerBack` 5 studs behind the floor centre.
  - Pen floor 56×32; red fence and its config removed. `PlotDecor` (budget `MaxParts` 140): checkered stone path from the platform to the tower, 2 flower beds, 2 two-tone bushes, 2 voxel trees behind the tower, 2 lamp posts (neon + point light) at the platform's back corners.
- [ ] 6. UI fixes. **Code done and pushed, NOT yet run in Studio** (same reason as step 5):
  - Zone names: the dark strip and its black edge are gone; the name is outlined zone-colour text on an invisible part lying on the grass.
  - Plot name: a wooden entrance sign at the pen front (right of the path), with the name in a billboard just above it (`OwnerSignMaxDistance` 70), hidden in throw mode.
  - Custom prompts (`PromptController`, `Config.Prompt`): Place / Buy cube use `Style = Custom`: object text, a red action pill, a blue key pill; on touch the whole thing is a tap target; a hold bar when `HoldDuration > 0`.
  - No overlaps (`WorldLabels`, `Config.WorldLabels`): every world label is tagged with a kind (Prompt 60 > Spot 50 > Plot 40 > Income 30 > Rarity 20 > Zone 10). Each frame, any label whose screen box hits the HUD (boxes re-read every 0.25s) or a higher-priority label is hidden. Spot and Plot labels are hidden in throw mode. Zone-name boxes shrink to the text's width. This handles THROW vs MEADOW and THROW vs the plot name.
  - To check: walking and throw-mode views, phone layout, and that labels don't flicker at the edges (add hysteresis if they do).

### Look & feel note (approved 2026-12-08)
1. **Lighting** (`Config.Lighting`): Future lighting, set in `default.project.json` because scripts can't set `Lighting.Technology`. A bright blue sky with puffy `Clouds`, a warm high sun with crisp shadows, and coloured ambient (sky-blue shade, warm outdoor fill). Add ColorCorrection (saturation about +0.35, contrast about +0.15, slightly warm tint), a soft Bloom (low intensity, high threshold so only neon and white glow) and a light Atmosphere haze that keeps far zones readable. Snipe looks punchy and glowy; we match that feel. Before/after screenshots from the same camera.
2. **Animals:** the Owl built two ways, shown side by side with the Snipe frames.
   - **(a) Code-built:** about 3× denser blocks (0.5-stud voxels instead of chunky ones), a rounded body, a face (big eyes with highlights, beak, brows), ear tufts, folded wings, tail and feet, in 2–3 tones per area. Same-colour neighbours are merged into larger boxes (greedy merge), so a model is about 60–120 parts. Each animal is built once as a template and then cloned. Parts have no collision or queries, and small parts cast no shadow.
   - **(b) `generate_mesh`:** prompted "voxel-style cute owl, blocky, Lego-like". It's a MeshPart, so it would be saved as `.rbxm` under `src/` (still synced by Rojo). If you pick (b), GDD §14's "no mesh assets" rule changes.
3. **Reveal punch** (`Config.Reveal`, `Config.FlightCam`, `Config.Egg`, new `Config.RevealPacing`):
   - **Dice:** real 3D golden dice (shiny gold material, inset dark pips, rounded-looking bevel blocks), placed in front of the camera so they pick up Future lighting and Bloom. Each one tumbles in from deep, spinning toward the camera, then thuds into a row.
   - **Flight:** the screen dims, a white vortex (rotating spiral beams) wraps the path, and the camera rides behind the boomerang. Zone pills fade in and out as each band is crossed.
   - **Egg:** a studded voxel egg with a stripe or spot pattern in the zone palette. Each step punches the camera in and pops a side callout word (`BIG!`, `HUGE!`, `GOLD!`) in its colour.
   - **Pacing tiers:** Common about 2s total (fast dice, no egg steps), Uncommon about 3s, Rare about 5s, Epic about 7s, Legendary about 10–12s. Every duration is in Config.
4. **Our twist** (`Config.Return`): after the card, the camera pulls back over the shoulder and holds a wide view. The boomerang spins home with its trail, the animal hangs under it at readable size, and it lands in the hand with a small flash. The animal's icon then pops into the hotbar slot with a bounce.
5. **Pen + plot** (`Config.Pen`, new `Config.PlotDecor`): a tall studded lattice tower like Snipe's, 3 wide × 2 deep, growing upward with capacity. Cubes go from 7 to about 9 studs, and animals fill about 85% of a cube. The thin beams become chunky studded beams in two tones. The red brick fence goes. Decoration: a stone path to the throw pad, flower beds, bushes, 2 voxel trees and lamp posts, kept within a part budget in Config.
6. **UI fixes:**
   - The plot-name billboard moves down onto the entrance sign, with a `MaxDistance` limit, and is hidden in throw mode.
   - The Place/Buy prompts use `ProximityPrompt.Style = Custom`, drawn by a client prompt controller in UIStyle: a red action pill, a blue key pill, and a hold ring on touch.
   - The dark zone strips are removed. Each zone name becomes big outlined text in the zone colour, lying on the grass.

**Decisions (all approved yes):**
- **(A)** Pacing follows the *best* of rarity, size and mutation, so a Common that rolls HUGE gets the Rare-length show with its egg steps. Otherwise that roll would be hidden.
- **(B)** Common and Uncommon cards auto-continue after about 1s (a tap still skips). Rare and above wait for a tap.
- **(C)** Dice stay at 5 for every rarity, because Luck is the product of 5 dice. Commons just roll them faster, all at once.

## M2 look & feel note (approved 2026-12-07: a dice only on catches; b BIG added; c luck^0.3; d lattice tower instead of pedestals)

Covers REFERENCE.md phases 4–8: flight, egg, hatch and card, return, pen and My Animals. The phases are numbered 0–8, so this note treats "4–9" as 4 through 8. Art, icons and dice are all built in code; nothing is copied from Snipe.

1. **Flight + dice** (`Config.FlightCam`, `Config.Luck`):
   - On a catch, the thrower's view slows the boomerang to ~4s while the camera chases it from behind and above.
   - The screen dims to 40% and white spiral trails wrap the path, plus the existing speed lines.
   - `🍀 Luck x1 🍀` sits top-centre. Five golden voxel d6 tumble toward the camera one at a time (0.35s apart) and land in a row at the bottom-middle.
   - Each die pops `xP` (its pip count), which flies up into the counter. The counter rolls up live (x6 → x12 → x72 …).
   - The total slams in mid-screen, huge with a rainbow gradient and sparkles, then shrinks back into the badge.
   - Zone pills (dark translucent, zone name in its colour) fade in and out as the boomerang crosses each band.
   - Misses keep today's fast flight, with no dice.
2. **Egg escalation** (`Config.Egg`):
   - A voxel egg in the zone's palette lands at the hit spot, with rotating light rays and sparkles.
   - `[1 in N]` hangs above it, where N = the animal's odds in its zone × the size odds × the mutation odds.
   - Every ~1.5s it climbs one tier: through each size up to the one rolled (BIG green, LARGE blue, HUGE purple, GIANT gold), then the mutation (Gold, Diamond, Rainbow re-texture the egg).
   - Each step grows the egg, changes its pattern, recolours the `[1 in N]`, shows the size word under the egg, and punches the camera in.
   - A plain Normal-size common shows one `[1 in N]` for 1.2s, then hatches.
3. **Hatch + card** (`Config.Reveal`):
   - The egg bursts into voxel shards and the animal pops up at its size scale with the rays still behind it.
   - The name types in letter by letter (white, outlined). Under it: the rarity word in its colour, a mutation tag above the name, then `+$X/s` in green and the size word huge in its colour.
   - Our own square confetti falls, and TAP TO CONTINUE shows at the bottom. A tap mid-sequence skips to the next step.
4. **Return:** the camera swoops back over the shoulder, and the boomerang flies home with the animal held under it, shrunk. It lands in your hand, and the animal pops into the hotbar.
   - Other players see a normal throw, then the boomerang hovering and glowing at the catch spot until your reveal ends. They don't see the egg.
   - The server holds the next throw until the reveal ends (with a max timeout).
5. **Hotbar + backpack** (`Config.Hotbar`):
   - A custom bottom-centre hotbar replaces Roblox's backpack. Slot 1 is the boomerang; slots 2–4 are carried animals (3D voxel icon + `$X/s`), newest first.
   - Holding an animal slot carries the animal in your arms.
6. **Pen** (`Config.Pen`, pedestals, as locked in SCOPE §4):
   - A 3×2 grid of studded pedestals next to the throw spot. Each placed animal stands on one, at its size scale and with its mutation look, under a floating green `$X/s` label.
   - Walk up carrying an animal and a PLACE prompt appears (tap or E). If every pedestal is taken, a red `Pen full!` banner drops in.
   - A wooden sign with a red price pill (`🐾 6 > 7  $500`) sells the next pedestal.
7. **My Animals panel** (`Config.AnimalsPanel`):
   - A blue paw tab on the right edge opens a right-side panel (~45% width on phones) with a yellow `My Animals` header. A red `>` tab on its left edge closes it.
   - `ON YOUR PLOT n/6`, then cards: a 3D icon in a rarity-coloured square, the mutation tag, the name in its rarity colour, the size word and `$X/s` in green, and PICK UP (blue) / SELL (red).
   - `BACKPACK n` cards have EQUIP (green) / SELL.
   - A big green EQUIP BEST button is pinned at the bottom. Selling pays 60× the $/s.
8. **Also in M2** (no new look): the HUD cash and $/s badges go live (income every 1s), ProfileStore saving, and a "Welcome back! +$X" popup (offline earnings: 50%, 8h cap).

**Open decisions:**
- **(a)** Dice only on catches (proposed), or on every throw?
- **(b)** Add a BIG size tier: Normal 65% / Big 20% x1.25 / Large 10% x1.5 / Huge 4.5% x3 / Giant 0.5% x10 (proposed), or keep the 4 tiers?
- **(c)** Luck = the product of 5 real d6 (x1 to x7,776), applied softly to the size and mutation odds as `luck^0.3` (x864 → about ×7.6 chance).
- **(d)** Pen: keep the locked pedestals (proposed), or switch to Snipe's lattice tower?


## M1 closed (2026-12-07)

- **Phone scaling verified:** on the iPhone 17 Pro (device simulator, landscape, 750×381), the meter, its icon and LEAVE all shrink with the HUD (`UIStyle.screenScale`). Nothing overlaps and the meter stays clear of the cash badges. A LEAVE tap exits throw mode and isn't counted as a throw. No script errors. Screenshots are in `assets/screenshots/m1-phone/`.

## M1 round 3b (2026-12-07): framing A, ground banners, bigger Lucky badge, touch layout

- **Camera:** `Config.ThrowMode.Framing = "A"`, with A tuned to Right 7 / Up 14 / Back 14 / LookAhead 42 / LookRight 9. The entry swoop, the locked view and the leave swoop all read the chosen framing, including its FOV.
- **Zone signs → ground banners:** each band's start edge gets a dark strip with a black edge, lying flat on the field, with the zone name in its colour (`WorldStyle.Banner*`). They're on the ground, so they never reach the HUD in walking or throw mode. Far banners are deeper (`BannerDepths` 9 / 18 / 26).
  - A Top-face SurfaceGui lays its text along the part's Z axis, so each strip is built lengthwise in Z and turned 90°.
  - **Limit:** from the throw camera, FOREST is only just readable and SAVANNA isn't, because flat text 70–110 studs away is very foreshortened. Tilting the banners was rejected: animal rows start 5 studs inside each band edge, so a tilted banner either clips through animals or hides the start of the next band.
- **Lucky Throw badge:** 1.5× (300×69, count pill 44).
- **Small screens / touch:** every HUD group gets a UIScale of viewport height / 720, clamped to 0.55 (`Hud.ReferenceHeight`, `MinScale`). On touch devices the cash and $/s badges sit right of the menu column and above the thumbstick zone (`TouchMoneyLeft`, `TouchMoneyBottomScale` 0.68).
- **Verified:** PC walking and throw mode; iPhone 17 Pro landscape (device simulator, 750×381 viewport) walking, and throw mode entered with a tap. No script errors. Screenshots are in `assets/screenshots/m1-round3b/`. Studio is back to the default viewport.
- **Still rough on phones:** the timing meter and LEAVE button don't scale yet. In throw mode the meter sits right next to the cash badges (touching, not overlapping). *(Fixed; see "M1 closed".)*

## M1 round 3 (HUD, canyon, text, camera): built 2026-12-07, waiting on your camera pick

Built as approved below. Screenshots are in `assets/screenshots/m1-round3/`.

### Done
- **HUD** (`HudController` + drawn `src/client/UI/Icons.luau`; settings in `Config.Hud`):
  - **Top-centre:** "RANGE: 0" with a "NEXT: FOREST 0 / 1,000" bar. Range is a placeholder until M3; the 1,000 is real.
  - **Bottom-left:** cash (coin) and $/s (up arrow) badges, both placeholders.
  - **Left:** orange Shop, purple Index and green Quests buttons (cart, book and clipboard icons). Each pops "Coming soon!" and slides off-screen in throw mode.
  - **Top-right:** Lucky Throw badge with a clover and a **real** `n/15` count. `ThrowService` keeps the count in the `LuckyThrowProgress` attribute and wraps at `Config.LuckyThrow.Every`. The x5 luck itself comes in M4.
- **Canyon** (`src/server/World/CanyonBuilder.luau`, `Config.Canyon`, per-zone `Palette.Canyon`):
  - Stepped checkered cliffs (16 / 32 / 40 studs) fill each 32-stud gap; neighbouring fields share one wall. The old brick walls are gone.
  - Decorations per zone:
    - **Meadow:** round trees, bushes, flowers.
    - **Forest:** pines, mushrooms.
    - **Savanna:** sandstone cliffs, acacias, cacti.
  - **2,430 parts** for 7 walls. Whole workspace: about 4,300 parts / 6,500 instances. Decor has no collision and no stud textures. The decor cap is `MaxDecorPartsPerWall`.
- **Text:**
  - **Banner:** straight, centred under the RANGE bar (`BannerTopScale` 0.31), slam kept.
  - **Meter:** "POWER" removed; a drawn boomerang icon sits above the bar. The meter moved down to `TopScale` 0.22.
  - **Rarity tags:** one coloured word, sized in studs plus a px minimum (`TagStuds`, `TagMinPx`). Faded tags sit at 0.45 transparency.
  - **Zone signs:** about 3× bigger (34×10 studs). They alternate sides and step up in height per zone (`ZoneSignHeightStep`), so near and far signs don't overlap. The Meadow sign sits at least 44 studs out.
- **Camera:** three presets in `Config.ThrowMode.Framings`, chosen with `Framing`:
  - **A:** character lower-left, camera higher and pulled back.
  - **B:** character centred, camera higher.
  - **C:** tight over the shoulder (default until you pick).

### Verified in Studio (solo, PC)
HUD in free mode and throw mode, the "Coming soon!" pop on Shop, the menu sliding away (Position X -120 in throw mode), a throw moving the Lucky count from 0/15 to 1/15, the meter icon, the straight banner, tags far and near, the canyon in all three zones, and all three framings. No script errors.

### Not checked / rough edges
- **Phone / device simulator:** not run. On touch, the cash badges sit where the thumbstick is (they don't block input).
- **Free-walk camera:** at low angles the far signs still sit near the RANGE bar.
- **Outer walls:** the outermost cliffs (left of plot 1, right of plot 6) end with a 10-stud ridge and a drop.

## Round 3 note (approved 2026-12-07)
HUD (Snipe layout, placeholders + "Coming soon!"), canyon (checkered stepped cliffs, voxel decor, per-zone palettes, instance budget in Config), text fixes (straight banner, meter icon instead of POWER, one-word rarity tags with a minimum size and lighter fade, much bigger signs), and 2–3 camera framings to pick from. Decisions: the left buttons slide away in throw mode and the meter stays left; the Lucky counter counts real throws now.

## Milestone 1 round 2 (2026-12-07)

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
- In the device simulator, `user_mouse_input` coordinates (including `instance_path`) land scaled toward the top-left (sent 690,290 → arrived 628,270 on the iPhone 17 Pro). Small buttons near the right/bottom edge get missed. Log `InputBegan` positions and compensate.
