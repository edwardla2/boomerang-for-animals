# Working notes

## Where we left off (Milestone 1, throw rework)

At WIP commit `3ead03a`, the throw was rebuilt as **aim + charge**:

- `src/client/Controllers/AimController.luau` handles hold-to-aim input (mouse and touch), the target circle, the dotted path preview and the charge meter. Releasing calls `ThrowController.throw(target)`.
- `src/client/Controllers/ThrowController.luau` handles flights: prediction, server results, the bigger boomerang with its trail, and carrying the caught animal.
- `src/client/Controllers/ArmSwing.luau` is a procedural throwing arm on the right shoulder. It is broken (bug 1 below).
- `src/server/Services/ThrowService.luau` validates the target with `Layout.isValidTarget` and rejects bad ones with `BadTarget`. It catches only at the target when the boomerang arrives, picking the nearest animal centre within `Config.Aim.HitRadius`. The 250 ms lag rewind is unchanged.
- `src/shared/Layout.luau` has `aimTarget` and `isValidTarget`. `src/shared/BoomerangPath.luau` has `outboundPointAtAlpha`, used by the path preview.
- `src/shared/Config.luau` has a new `Config.Aim` block and an updated `Config.Feel` block (boomerang look, trail, arm swing).

Verified in a solo Studio playtest:
- The aim circle and dots follow the cursor, and the distance grows from 12 to 120 studs over 1.0 s.
- A throw caught a Bunny at the target.
- The server rejects targets beyond max distance, in another lane or behind the platform.
- The boomerang is big, spins and has a trail. Only Rare and above show name labels.

Not tested: touch input (including the camera holding still while dragging on touch), and two clients side by side.

Next: fix the two bugs below, then playtest the whole throw. After that comes Milestone 1 step 5 (feel pass: catch pop, swing while carried, camera kick, "Caught X!" toast).

## Open bugs

### 1. Arm swing never shows
- **Symptom:** the right arm doesn't move back while charging or swing forward on release.
- **What's known:**
  - At full charge the meter fill is 1 (yellow) and the hand stays at rest (hand Z relative to `UpperTorso` ≈ -0.05).
  - Overriding the joint does work: a test run from the command context set `RightUpperArm.RightShoulder.Transform = CFrame.Angles(math.rad(-70), 0, 0)` in a `RunService.PreSimulation` connection, and the hand moved behind the torso (Z ≈ 1.31). The same write in `PreRender` or `PostSimulation` gets overwritten by the Animator.
  - `Motor6D.C0` is read-only on the character ("Unable to assign property C0"), so the C0 approach is out.
  - A temporary `character:SetAttribute("DebugArmDeg", …)` inside the `ArmSwing` PreSimulation loop never got set, even mid-charge.
- **Next step:** find out why the loop never runs or never sees any state. Either `ArmSwing.start()`'s `PreSimulation` connection isn't firing, or `setWindup` never stores anything in `states`. Put a print in `setWindup`/`stateFor` and at the top of the PreSimulation handler.

### 2. Charge meter not visible
- **Symptom:** no meter above the character while charging.
- **What's known:**
  - The `ChargeMeter` BillboardGui (now parented to `Workspace.AimVisuals`) is `Enabled = true`, its `Adornee` is the `HumanoidRootPart`, and its fill Frame updates correctly (size 1 and yellow at full charge).
  - It was first parented to PlayerGui; moving it to Workspace didn't help.
  - It doesn't show in `screen_capture` or `video_capture`. Name-label BillboardGuis on animals do show.
- **Next step:**
  - Check `AbsoluteSize`/visibility on the inner Frames.
  - Try `LightInfluence = 0` and `AlwaysOnTop = false`.
  - Try a plain TextLabel instead of the nested Frame + UICorner.
  - Try adorning a part other than HumanoidRootPart.
  - Confirm it isn't hidden behind the head: `MeterOffset` is 4.2 studs above the HumanoidRootPart, and the camera sits at about that height.

## Tooling gotchas
- Studio's command context (`execute_luau` in Edit) caches required modules. After Rojo syncs, test shared modules in a fresh Play session instead.
- The `user_mouse_input` tool takes screen coordinates that exclude the top-bar inset, i.e. `camera:WorldToScreenPoint`, not `WorldToViewportPoint`.
- `screen_capture` shows the client view during Play. To get frames from `video_capture` without ffmpeg, there's a Swift helper (`frames.swift`) in the session scratchpad. It's lost when the scratchpad is cleared; rebuild it with `AVAssetImageGenerator`.
