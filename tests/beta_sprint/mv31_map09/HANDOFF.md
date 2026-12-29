# mv31-map09 road finish handoff

Owner: 09. Stage: COMPLETE (owner scope); Integration: PENDING; Human QA: NOT_RUN.
Base: `8bfd7c0f07b2dff840f429229fdc1f9972224662`.
Branch: `feat/mv31-map09`; worktree: `E:/godot/worktrees/mv31-map09`.

Ordinary road tops now use warm stone and thin inset borders; Surface sides are teal-gray and Inner sides violet-gray. Procedural fine grain uses existing geometry. Yellow FALL_TARGET_SUPPORT and green EXIT_GOAL meshes are explicitly excluded. Existing gate, mechanism and nonwalkable exclusions remain. Their blue/purple cubes intentionally retain original colors. No imported assets or license additions.

Production scope: only `path_finish.gd` and `path_finish.gdshader` under `game/levels/mutsumi/spatial_chapter/visuals/`. No Runtime, Foundation, map geometry, camera, UI, saves, asset masters or project configuration changes.

## Actual verification

- `python tests/beta_sprint/mv31_map09/run.py mv31-map09-check01`: Godot 4.7.2 headless, 55 assertions PASS across five real Host maps. State, level data, transforms, mesh references, base colors and protected yellow/green/roof materials checked; repeat bind exercised.
- `python tests/beta_sprint/mv31_map09/run.py mv31-map09-render03 --render`: Godot 4.7.2 OpenGL compatibility, hidden offscreen process, isolated APPDATA/LOCALAPPDATA/TEMP/TMP, Dummy audio, no OS input. Fourteen GPU screenshots: five entry before/after pairs plus Gate and Combined Inner pairs reached through formal actions. State equality checked around captures.
- Both exit 0, stderr empty; no ERROR/leaked/still-in-use markers in stdout. Host/audio teardown allowed to complete before quit. This is not proof of absence of every possible lifecycle leak.
- All seven after frames reviewed, Combined Surface and Inner before/after pairs reviewed directly. Earlier render01/render02 retained; render03 is final evidence because render02 retained a finishing node across the second Inner map reload.
- Evidence: `E:/godot/qa/mv31-map09-render03` and `E:/godot/qa/mv31-map09-check01`; hashes in `evidence_sha256.json`.
- Four-camera full regression, Solver, full gameplay, Forward+ and human blind play: NOT_RUN (visual-only scoped verification).

## Integration

00 can cherry-pick this commit onto the exact base or its descendant. API unchanged: instantiate `path_finish.gd` as a child and call `bind(host)` after Host creation. Existing chapter binding needs no change. Do not install a second instance alongside an existing one. Host remains responsible for geometry replacement and state colors. New shader is opaque for ordinary roads, so future special road colors must be excluded or explicitly integrated before introducing new status semantics. Gate/goal/yellow/mechanism exclusions cover current tested roles.

No changes to first-stage branch or evidence. Push/remote SHA and working-tree status are recorded in the final delivery message after commit verification.
