# MV71 / 005 · Classic GL highlight response

Base 9481b073054c69a2ea6638a6dea07cee261965a7. Only new production file is game/levels/mutsumi/batch_01/levels_3d/actor_highlights.gd. No host edits or new assets. In batch_01/l01_3d/l01_presented.gd after presenter.bind, once per level instance, 00 adds

```gdscript
var highlights := preload("res://game/levels/mutsumi/batch_01/levels_3d/actor_highlights.gd").new()
add_child(highlights)
highlights.bind(self)
```

Uses MV70's key-facing bright albedo response (up to 27%) on private copies of both character reveal and settled materials. Keeps presenter progress, world selection, lighting and geometry. Exiting restores owned entries. Assumes the current fixed key direction and reconstruction source. Recheck if changing shader syntax, character material inputs or light orientation. Two missing or ambiguous insertion points cause a no-op. No per-frame script.

## Evidence

Official 4.7.2, RTX 5060 Ti, isolated desktops and profiles, fixed 60 simulation, source only. In repo root run with fresh output paths for repetition.

```
python -B tests/beta_sprint/mv71_art005/run.py E:/godot/qa/mv71-art005-base-1798667601353 baseline
python -B tests/beta_sprint/mv71_art005/run.py E:/godot/qa/mv71-art005-z-1798667588717 candidate
python -B tests/beta_sprint/mv71_art005/verify.py E:/godot/qa/mv71-art005-base-1798667601353 E:/godot/qa/mv71-art005-z-1798667588717
```

Candidate and baseline use the same probe. Isolated baseline omits this one module. Compare receipt.json and protected.json (34 matched paths per run). Initial discarded harness run E:/godot/qa/mv71-art005-b-1798667536736 timed out waiting for idle after goal. Fixed by waiting for LEVEL_COMPLETE instead. Both final runs exit 0, baseline 1497 and candidate 4336 checks per renderer with no failures. Counts include per-material scope/restore assertions.

- Each renderer compares 44 matched L01–05 frames and S01/S05 start controls. L01 includes four angles, three sizes, five transition phases, completion and replay. L02/04/05 sample shift and Inner, L03 crosses the link. Every classic level rolls, lands and resets. Both spatial samples and Forward+ all pixel-identical in RGB. Matching classic poses and phase data. All 44 GL classic frames changed within 92 horizontal and 136 vertical pixels of projected foot (bounding test, not a silhouette mask).
- L01 960×720 top hair rectangle x[64,94) y[318,333) all RGB channels >=250 falls from 437/450 to 0/450. This does not measure the whole actor. GL hair detail returns, skin remains brighter than Forward+ during face-up roll. L01 1280×900 actor crop x[55,148) y[387,469) identical on spawn, replay and reset within each run. No visible retained transition in sampled frames.
- Candidate directory gl_compatibility.png shows before/after pairs. detail.png columns are Forward+ baseline, Forward+ candidate, GL baseline, GL candidate. Per-method JSON lists changed pixels, max and min signed differences, max absolute offsets from foot.

Owner local PASS. Host binding and integrated build NOT_RUN, PENDING_00. Human QA PENDING. No release, other GPU or exhaustive campaign testing.
