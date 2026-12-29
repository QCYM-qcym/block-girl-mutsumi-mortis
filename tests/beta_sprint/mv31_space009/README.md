# MV31 Owner009: native level camera / HUD clearance

Base: `8bfd7c0f07b2dff840f429229fdc1f9972224662`.
Owner branch: `feat/mv31-space009`.
The only production change is `game/levels/mutsumi/batch_01/l01_3d/presenter.gd`.

## Problem and change

The L03 1920x1080 north view reproduced the actor head entering the HUD in
`E:/godot/qa/mv30-hud-package01/009_mutsumi_l03_1920.png`.
The old camera centered the board in the full window and reserved a fixed,
symmetric height fraction. Its two opposite cube corners were not a valid
projected bounding box after camera rotation.

The presenter now reads the existing native HUD header, cue, feedback and footer
rectangles, reserves 12 pixels, and fits/centers scenery plus all route cube
envelopes inside that opening. All eight envelope corners are included.
Both worlds remain in the bounds so shifting worlds does not change composition.
Cue opacity does not remove its reserved space. The existing world-unit padding
is removed because it duplicated the pixel safety margin and reduced map scale.
No HUD writes, scene attachment changes, movement/input geometry changes,
rule changes, art changes or project settings are included.

## Reproduce

Run from this worktree with Python and the approved Godot 4.7.2 executable:

```powershell
python -X utf8 tests/beta_sprint/mv31_space009/run_isolated.py --engine E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe --output E:/godot/qa/mv31-space009-new-run --renderer forward_plus
python -X utf8 tests/beta_sprint/mv31_space009/compare.py --baseline E:/godot/qa/mv31-space009-red01 --result E:/godot/qa/mv31-space009-new-run
```

The output must be a new directory. The runner copies the project, imports only
that copy, and creates a private Windows desktop. It never switches desktops,
activates user windows or injects OS input. Only the child process it creates
can be terminated by its timeout. `forward_plus` selects D3D12; the alternate
`gl_compatibility` selects OpenGL. Neither changes project settings.

`framing.gd` instantiates the five real L01-L05 scenes, calls native world shifts
and view rotation requests, and captures 120 frames: 5 levels x 2 worlds x
3 actual viewport sizes (960x720, 1280x720, 1920x1080) x 4 views.
It checks actual actor mesh projections, route envelopes and scenery clearance,
view/shift completion, stable camera size, unchanged logical state and displayed
cell coordinates during idle frames, successful captures, and >98% use of at
least one safe-area axis. The occupancy check prevents arbitrary extra zoom-out.
The comparison verifies matrix completeness, the original L03 regression,
relative linear map scale, and SHA256 equality of tested production/harness files.

## Evidence and limits

- `E:/godot/qa/mv31-space009-red01`: original camera, regression reproduced.
- `E:/godot/qa/mv31-space009-green01`: intermediate passing clearance result,
  superseded because it retained redundant world-unit padding.
- `E:/godot/qa/mv31-space009-green02`: final D3D12 matrix; see `report.json`,
  `comparison.json`, `graphical.log` and PNGs.

The projected route envelopes cover possible actor placement, but screenshots
show native spawn positions; this is not a full playthrough or Human QA.
The rectangular safe area conservatively reserves the header across the width.
It depends on the current approved HUD fields and full-window SubViewport
attachment. HUD structure/coordinate-system changes require revalidation.
Integration and release acceptance remain with 00/08/12.

No manual wiring is required: L01-L05 already inherit this presenter. Integrate
only the owner commit onto a compatible base; do not replace scene Hosts or HUDs.

Import caveat: the final isolated import reported ThorVG errors for the unchanged
`production/ui/beta_shell_01/icons_source.svg`. The baseline import already warned
about that SVG's invalid canvas dimensions. The native level graphical log has
no script/render errors; all captured native HUDs use their existing glyphs.
This owner did not alter or repair the asset master. The evidence does not claim
a clean import of every asset in the repository.

Final result: 120/120 cases, 1206 checks, zero failures on Godot 4.7.2 Forward+
D3D12 (RTX 5060 Ti). Original regression run: 68 failed clearance checks.
Relative linear map scale is 83.91%-115.49% of the original clipped framing;
L03 1920x1080 north is 83.91%. Every final frame fills >98% of at least one
safe-area axis, so the reduction is bounded by the complete visible/route bounds
and HUD opening rather than redundant zoom padding. Camera and probe source
SHA256 values match the captured project copy (`comparison.json`).
