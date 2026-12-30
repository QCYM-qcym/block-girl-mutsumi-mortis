# MV74 / 005 · Menu iris B

Source c4c987a187aa824f3184b7b7bcb4b195d192a503. Only game/shell/visual_02/menu_iris.gd and this test directory. No new external assets. 00 owns host wiring. Once backdrop is ready, in menu_view.gd:

```gdscript
var iris := preload("res://game/shell/visual_02/menu_iris.gd").new()
backdrop.add_child(iris)
iris.bind(backdrop)
```

If construction precedes tree entry, defer bind until backdrop.ready. The child tracks model replacement. No extra calls on world changes. unbind() or freeing the child restores the previous state. Do not add multiple instances. The module skips an existing override. Current two painted face names, 1024-square UV layout, Model and Viewport/Stage/Character are required. Recheck any UV or naming changes.

Uses the MV73 B falloff on a private image and cloned StandardMaterial3D. No new lights, specular changes, hair or skin treatment. The thread works on the local image only. Original eyes remain visible until replacement (1–6 rendered frames in this probe, not a wall-clock guarantee). Readback, upload and joining an unfinished task during rapid changes can cost main-thread time. No per-frame work once settled. No performance budget certification. Do not reuse for gameplay.

## Isolated evidence

Godot 4.7.2 official, RTX 5060 Ti, private desktops and temp profiles. Re-run from project root, replacing the output path with an unused sibling for each new run.

```
python -B tests/beta_sprint/mv74_art005/run.py E:/godot/qa/mv74-art005-check-1798669965521
python -B tests/beta_sprint/mv74_art005/verify.py E:/godot/qa/mv74-art005-check-1798669965521 E:/godot/qa/mv73-art005-study-1798669186843
```

- E:/godot/qa/mv74-art005-check-1798669965521/forward_plus.png and gl_compatibility.png show before/B cropped from native 1920×1080 menu SubViewport frames. Actual backdrop, no Shell overlays. Both characters at rest, turn and lean (24 simulated steps then frozen). 36 PNG captures. B keeps the painted highlight positions and slightly deepens the pupil. No apparent added cheek shine or hair change. 12/12 same-pose full RGB restores exact. Eye change bounds checked, 7941–8265 changed pixels per frame. See metrics.json for count, max and mean of changed pixels' largest channel differences.
- MV73 optional historical comparison is diagnostic. Wakaba still and turn matched both backends. Mortis frames differ already at baseline (different gesture history and host revision). Use same-run comparisons for acceptance. The new B weights match MV73, no claim of historic Mortis frame identity.
- Both renderer logs show 14 released pairs each (material and ImageTexture WeakRef). Includes unload, normal replacements, unbind, rapid interruption and final scene teardown. First probe E:/godot/qa/mv74-art005-check-1798669932064 failed immediate same-frame release assertions. Same module passed when checking after a frame boundary. This checks reference lifetime, not driver VRAM. protected.json verifies project settings, backdrop and two GLBs in the worktree and private copy.
- Owner local PASS. Shell integration PENDING_00, Human QA PENDING. Build, other GPUs, continuous-motion user testing NOT_RUN.
