# Marker layout follow-up

Requested by 00 after the initial camera audit. Production scope is exactly
game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd.
The earlier README's no-production-change statement describes the previous audit commit only.

## Wiring by 00 (not applied to Host in this branch)

    var layout = preload("res://game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd").new()
    host.add_child(layout)
    layout.bind(host)

Bind after the actual spatial Host is ready. Attach ONE instance per Host.
Module is extends Node; bind(host: Node) -> void. bind(null) restores original
offsets and disables processing. Removal restores surviving labels. No other
Owner module dependency or production Host/scene/project patch is included.

## Behavior and ownership

Only existing billboard Label3D children of geometry_root/ActionMarkers are
eligible. Actor face-number labels and marker dots are untouched. Labels retain
their authored transforms, text, color, font, visibility and anchor metadata.
Only Label3D.offset changes. No depth/material override, no Runtime calls/state
writes, and no geometry changes. Runtime permission remains authoritative.

Every frame after Host processing, compute a conservative actor screen rectangle
and visible cube screen rectangles, then greedily place labels around their
original anchor rectangles. Candidates are deterministic (face/kind/text order),
bounded to 256px per axis, with viewport margins and inter-label spacing.
Screen displacement is converted back to the label's pixel units, accounting
for camera projection and viewport size. Base offsets are remembered per label
instance, not accumulated. Recreated markers after reset/shift are rediscovered;
dead references are pruned. Repeated bind of the same Host is idempotent.

Current formal labels are centered, unwrapped billboards. Font metrics plus
outline give conservative bounds; future wrapping, fixed-size or custom shader
labels need another audit. Future dense layouts may have no collision-free
candidate: retain text and choose lowest-cost placement, never hide clues.
Projected cube bounds are conservative; labels can move beside rather than
over a platform. No new leader lines, HUD changes, A2 assets or permissions.

## Reproduction

Use the initial README command with these suffixes and a NEW output directory:

- --probe marker_readability.gd --baseline : old behavior, expected red overlap assertions
- --probe marker_readability.gd : attach module in test harness only, full 216-frame matrix
- --probe marker_lifecycle.gd : restoration, nonzero authored offsets, reset and teardown

Use the verified 4.7.2 non-console executable supplied by 12:
E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe

## Evidence history (never overwritten)

- E:/godot/qa/mv30-space009-marker-red01: 83 checks, 4 expected failures:
  S01 initial NORTH/WEST overlap at both sizes; 8 native frames.
- E:/godot/qa/mv30-space009-marker-green01: initial actor-only layout;
  rejected by visual inspection because the label moved behind the occluder.
  Not the delivered implementation, even though its narrower checks passed.
- E:/godot/qa/mv30-space009-marker-green02: final mesh-aware layout and
  strengthened mesh-projection assertions; final totals in report.json.
- E:/godot/qa/mv30-space009-marker-lifecycle01: 13 checks, 0 failures.

Full matrix covers S01-S05 first shipped solution witnesses, both resolutions
960x720 and 1280x720, four quadrants, 27 real checkpoints, real world changes,
stable offsets, mutual-label/actor/block clearance, viewport enclosure, full
Runtime-state preservation and idempotent binding. Lifecycle checks use actual
Host reset and verify authored nonzero offsets restore and actor labels do not
change. Captures are isolated background desktop, never foreground input.

Renderer scope remains Compatibility/OpenGL; Forward Plus/D3D12 and Human QA
are NOT_RUN. This is an integration-ready independent module, not a claim that
00 has already wired it. Revalidate after concurrent visual modules are wired.

Final green02 result: 6000 checks / 0 failures / 216 native PNGs; analyzer PASS. Lifecycle: 13 checks / 0 failures. Original and final evidence remain separate.

