# Working notes

## Status (2026-12-06): Milestone 1 rework done, waiting for your playtest

GDD.md was updated first (§1a throw, §1b catch juice, §14 art style), then steps 1–5 of the plan.

### Done
- **Timing-meter throw** (`AimController`): hold to aim, and the direction follows the mouse or finger. A chunky POWER bar in the upper-left ping-pongs 0 → max → 0 linearly (`Config.Aim.SweepSeconds = 1.2`, `SweepShape = "Linear"`). The target circle slides along the aim in sync, and release throws at that distance. The max is now the end of the Meadow (126 studs), derived from `Config.World`. Meter styling lives in `Config.Meter`, fonts in `Config.UI`.
- **Throw swing** (`ThrowSwing`): a code-driven one-shot overhand swing on release, played on every client.
  - Old bug 1 root cause: these rigs use `AnimationConstraint` shoulder joints, not `Motor6D`, so the old `IsA("Motor6D")` lookup found nothing.
  - Old bug 2 (meter not visible) is gone: the meter is now screen UI.
- **Catch juice** (`CatchFX`):
  - The camera leans toward your boomerang on the way out and eases back after it turns.
  - On a catch: freeze-frame (0.1s, part of the shared timeline), white flash, a speed-line burst from the catch point, a camera kick, and a scale pop on the caught animal.
  - All values are in `Config.Feel`.
- **Voxel world** (`WorldBuilder`): checkerboard lane and ground, a saturated palette per zone (`Config.Zones[i].Palette`), and LuckiestGuy outlined signs.
  - Studs are a tiled Texture (`assets/stud.png`, uploaded as `rbxassetid://137443881193431`). `SurfaceType.Studs` did not render on the built parts in a playtest.
- **Voxel animals and boomerang** (`VoxelArt` layouts + `VoxelBuilder`):
  - All 7 Meadow animals are built from cubes. `AnimalCatalog` derives their `Size` from the art.
  - Forest and Savanna still use placeholder boxes (M2).
  - The boomerang is a chunky striped V, banked 35°.
  - Rare and up show a RARE/EPIC/LEGENDARY chip with the name. Uncommon has only a translucent green glow. Commons show nothing.

### Verified in Studio
- Mouse: the meter sweeps 18 ↔ 126 studs in about 1.2s. Hand throws were accepted, and one caught an Owl.
- Scripted throw at an animal's predicted position: caught a Chicken; the flash, speed lines and camera lean (about 7°, back to 0) all fired.
- Simulated iPhone 7 (666×374): touch arrives as `Touch`, dragging steers the aim, release throws, and the meter clears the thumbstick.
- No script errors. The `rbxassetid://203785492 … Asset type does not match` warning predates this work and isn't from our code (likely the avatar).

### Not tested / known rough edges
- **Two clients side by side**: not run. The MCP can only start a solo playtest.
- **Real phone**: only the Studio device simulator was used.
- Rarity tags overlap when several rare animals bunch up.
- The camera lean is subtle (about 7° on a mid-distance throw). Turn up `Feel.CameraFollowWeight`/`CameraFollowPush` if you want more.
- Speed lines are white and can get lost against the bright sky.
- About 1,800 static world parts (checker tiles), each with a stud Texture. Fine in Studio; watch performance on low-end phones.

### Playtest first
1. Throw feel: does a 1.2s linear sweep feel fair, and is the timing readable? Tune `Config.Aim.SweepSeconds`.
2. Catch moment: freeze, flash, speed lines, pop, then the carry home. Is it punchy enough?
3. On a phone, or the device simulator: meter placement and touch aiming.
4. Art: animal readability at distance, and tag clutter.

Next, after your OK: M2 (economy), including Range-capped reach, the dice luck roll, the reveal card, and Forest/Savanna voxel animals.

## Tooling gotchas
- Studio's command context (`execute_luau`) gets **fresh module instances**: requiring a controller there does not return the running game's copy. To test controller code, call its `start()` on the fresh copy.
- The `user_mouse_input` tool takes screen coordinates that exclude the top-bar inset, i.e. `camera:WorldToScreenPoint`. `mouseButtonUp` needs a position in the same call.
- In the device simulator, simulated clicks arrive as `Touch` input. Set the device in Edit mode before pressing Play, and set orientation only after a device is active.
- A freshly uploaded image can take a few seconds to appear in a playtest. Check with `ContentProvider:PreloadAsync`.
- `screen_capture` with `camera_position` works in Play for close-ups.
