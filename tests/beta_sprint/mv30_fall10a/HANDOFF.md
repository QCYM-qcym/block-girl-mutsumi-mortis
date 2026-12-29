# MV30 Fall10A landing contact echo

Owner 10A. Base: `d2dcf255601622e56879d48a1db09d824a831f1b`. Branch `feat/mv30-fall10a`, independent worktree `E:/godot/worktrees/mv30-fall10a`. Integration status: PENDING_00. Human QA: NOT_RUN. No edits to the integration worktree, Runtime/Foundation, rules, saves, settings, audio, maps, actor/Presenter or frozen assets.

## Integration by 00

After the real `spatial_level.gd` creates and adds `host` (so spatial_lab `_ready` has initialized Runtime), add:

```gdscript
var echo = preload("res://game/levels/mutsumi/spatial_chapter/visuals/landing_echo.gd").new()
add_child(echo)
echo.bind(host)
```

Only 00 adds these shared wiring lines; this branch deliberately does not edit spatial_level. The component has no external textures, shaders, sounds, dependencies or scene assets. It uses existing FallVisualState event validation, real Facade signals, and the real Host's `project_pose()` support anchor/normal. No second Event Bus. A host metadata weak reference prevents two copies; repeat binding is idempotent. Rebind/null bind, host exit and component exit disconnect observers and immediately free the mesh.

The echo requires a matching STARTED followed by native COMMITTED, matching current session/run/generation, result and trajectory. Rejects duplicates and stale events, Roll/Camera feedback, bad projection and absent/mismatched native starts. It appears on the formal support plane, 0.012 world units above it to avoid depth conflict, never at the actor center. One thin annulus expands from radius .23 to .58 and fades over .22 seconds. Colors are low saturation teal (`8eaaa7`) and indigo (`9393af`), alpha .26; tuning remains experimental. No actor scaling, pose changes, timers, Tweens, audio or gameplay writes.

Reduced Motion suppresses new echoes and clears a visible echo on its next process tick. Pause freezes elapsed time. Generation/run changes (including Reset/unload), interruptions and new native starts retire decoration. Runtime committed scope observation clears Reset synchronously even after Fall has already committed. This is optional decoration: bind mid-Fall without the STARTED record fails closed rather than inventing impact.

## Actual verification

Godot **4.7.2 stable official ed1daf0bf**, headless, isolated project and unique user profile. No graphical window, no external input, Dummy audio driver. The test uses real spatial_lab, Runtime, saved `perspective_fork_lab` authoring and Presenter; action requests and deterministic manual Presenter ticks complete the native transitions. No fabricated COMMITTED or completion tokens create the accepted ring. Re-emitting a captured old event is used only to verify duplicate/stale rejection. Audio bridge is closed in the test fixture to avoid unrelated audio playback cleanup warnings; production audio is unchanged.

Command from this worktree:

```powershell
./tests/beta_sprint/mv30_fall10a/run.ps1 -Evidence E:/godot/qa/mv30-fall10a-final-01
```

Final evidence path above contains `process.json`, `report.json`, stdout/stderr and the isolated copied project. **23 checks, 0 failures**, stderr empty. Coverage: real Fall/Camera distinction, no pre-contact echo, formal landing anchor, actor/World unchanged by effect, repeat binding and duplicate component suppression, pause/resume, duplicate/stale commit, live/new Reduced Motion, natural expiry and mesh removal, native cancellation/generation advance, Reset after commit and scene teardown signal cleanup. No `.godot` or importer noise is delivered.

Earlier append-only evidence:

- `E:/godot/qa/mv30-fall10a-red-01`: missing module RED (one check). Its initial harness hardcoded `real_host=true`; no real host was loaded in that missing-module run. Final harness reports actual host construction.
- `E:/godot/qa/mv30-fall10a-green-01`: 12 checks / 2 failures. Exposed missing-meta Godot diagnostic (fixed using has_meta), and too short test tick budget for the actual Fall. Not accepted.
- `E:/godot/qa/mv30-fall10a-green-02`: 18/0, with audio WAV/playback cleanup warnings; verbose diagnosis identified audio objects, no echo objects. Not final acceptance.
- `E:/godot/qa/mv30-fall10a-green-03`: 23/0, empty stderr after closing fixture audio and allowing teardown frames.

Remaining risk: headless checks establish event lifecycle and world placement, not visible art approval. 00 must add the explicit integration call and verify natural input, both visual worlds and contact readability in the integrated build. No new screenshot/video or Human QA PASS is claimed. Original approved Fall/Landing motion and its timing are unchanged. Only original procedural code is added, with no third-party resources or new license obligations. GitHub delivery SHA and remote verification are returned in the final handoff, not self-referenced in this commit.
