# MV32 Owner009 — optional spatial chapter framing

Base: `c0a704ace9063df21463991f6b7f34b74683b890`.
Branch: `feat/mv32-space009`. Production allowlist: only the new
`game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd`.
No production Host wiring is included.

## Behavior and integration

The original camera used a fixed map-span multiplier. The new module measures
all current-world platforms and fixed actor envelopes at every walkable support,
including every alternative landing, and fits their projection inside the native
HUD opening. It changes camera size and origin only; the native local basis,
orthographic projection, Runtime, map/input geometry, materials and assets remain
untouched. Rotation uses the continuously interpolated native camera basis, so
the computed fit changes continuously without tracking the moving actor.

Two feedback lines are reserved before a rejection occurs. Within the same
viewport the HUD reservation only grows; cue alpha changes do not resize it.
Current-world bounds keep distant hidden-world layouts from shrinking the board.
During a native world shift, the fit continuously expands toward the destination
and includes the traveling actor and all source platforms. Once the native world
commit replaces visibility, source bounds retire over 0.35 seconds while every
destination platform remains framed. Reset/generation change clears this history.

00 can attach after the existing Host is ready (HUD may appear later):

```gdscript
var framing = preload("res://game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd").new()
add_child(framing)
framing.bind(host)
```

The node runs at priority 50, after the native Host/HUD and before marker layout
and atmosphere at 100. `bind(host)` is idempotent; `bind(null)` or freeing the
module restores the native camera size/center. Unsupported map/projection or a
missing HUD does not opt in; unusable safe areas retain the native framing.
Do not change the existing Host, View contract or scene geometry to integrate it.

## Native graphical validation

Use a new output directory:

```powershell
python -X utf8 tests/beta_sprint/mv32_space009/run_isolated.py --engine E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe --output E:/godot/qa/mv32-space009-new-run
python -X utf8 tests/beta_sprint/mv32_space009/compare.py --baseline E:/godot/qa/mv32-space009-red02 --result E:/godot/qa/mv32-space009-new-run
```

The runner imports an isolated project copy and uses a private Windows desktop
that is never switched to. APPDATA, LOCALAPPDATA, TEMP and TMP point inside its
new evidence profile. No OS inputs, user windows, old packages or saves are used.
The test window disables content scaling exactly as the production Shell does;
window and render viewport sizes must both match the requested dimensions.
The engine is pinned to 4.7.2, Forward+ / D3D12; audio uses the Dummy driver.

The full matrix contains 588 captured checkpoints across five real wrappers,
960x720 / 1280x720 / 1920x1080 and all four native camera requests. S01/S03/S05
cover both reachable worlds; S02/S04 have empty authored inner worlds, so the
test preserves their real world-shift rejection rather than fabricating states.
It follows the first official solution of S01/S02/S03 and both east/south landing
solutions of S04/S05, checks all seven native Goals, idle stability, exact native
camera basis preservation on bind, uniform screen scale/translation, unchanged
logical state/geometry, and restore/rebind/unsupported-projection behavior.
Actual actor/platform bounds are checked after rendered motion frames, including
native fall and shift animations; all active face anchors remain in the HUD-safe
area at each checkpoint. This is projection/clearance QA, not a claim that every
back-facing or naturally occluded face becomes visible.

## Evidence boundaries

- `mv32-space009-red01`: diagnostic run with mismatched root scaling; superseded.
- `mv32-space009-green01`: parse-error diagnostic; owned process stopped, no pass.
- `mv32-space009-red02`: corrected native baseline, three S02 feedback/platform
  clearance failures reproduced at the three real viewport sizes.
- `mv32-space009-smoke01`: conservative both-world experiment; superseded because
  distant S05 worlds made the active board smaller.
- `mv32-space009-smoke02`: improved framing; strict bind-basis equality exposed
  tiny recomposition differences from assigning global_position. Final code
  changes the local transform origin while preserving the basis exactly.
- Final full evidence: `E:/godot/qa/mv32-space009-full01/` (report, PNGs and logs).

The module reads the current spatial Host and approved HUD fields. Revalidate if
those attachment/coordinate contracts change. Labels are handled by the existing
marker-layout owner; no label/material edits are made here. Human QA, real Shell
integration and release package verification remain NOT_RUN / pending 00 and 08.


## Final results

Godot 4.7.2 Forward+ / D3D12: 588 full-route captures, 40,875 assertions,
8,447 rendered motion frames; all pass. The visible-hint follow-up has 60
captures and 4,215 assertions; all pass. Total: 648 captures / 45,090 assertions.
Final full and visible-HUD graphical/import logs contain no errors or warnings.
Source SHA256 values match the isolated captured project copies.

Relative to the corrected baseline at the same viewport/viewpoint, S04 start
geometry is 1.425-1.596x its previous linear screen size; S05 is 1.086-1.392x.
The S02 feedback regression is resolved at all three sizes. At its constrained
north view S02 trades about 8.4% of linear size for clearance; other views fit more
closely. These are measured start-state comparisons, not a claim of identical
magnification at every route checkpoint.

Visible-cue follow-up:
`run_isolated.py --engine <approved-engine> --output <new-output> --probe hints.gd`
uses native `toggle_hint()` and rejected shift requests, with no OS input.
The corrected visible baseline `mv32-space009-hints-red02` has exactly three
expected clearance failures; `mv32-space009-hints-green01` has none. It asserts
that both cue and rejection are visible in the captured frame and that hiding or
showing the cue leaves the settled camera unchanged. `hints-red01` is superseded:
its final visibility assertion ran after a camera action cleared the feedback.
See `full01/aggregate.json` for combined counts and the final hashes.
