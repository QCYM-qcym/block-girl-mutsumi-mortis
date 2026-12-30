# MV76 / 05 — shared sky and water

Only production change is world_atmosphere.gdshader. Compared whitespace-split source with MV75 approved QA project mv75-art05-1798670968578. Identical tokens, indentation and empty lines cleaned. Already loaded by both chapters. No wiring required.

Isolated Godot 4.7.2, RTX 5060 Ti, 960x720, Compatibility OpenGL and Forward+ D3D12. From repository root run python -B tests/beta_sprint/mv76_art05/run.py E:/godot/qa/mv76-art05-UNIQUE --baseline and repeat with a different new folder without --baseline. Run review.py OLD NEW with Pillow. Left original, right integrated.
- Original E:/godot/qa/mv76-art05-1798671784212
- Integrated E:/godot/qa/mv76-art05-1798671765398 (forward_plus.png, gl_compatibility.png, *_shift.png, water.png, still.csv and renderer subdirectories)
- Earlier timing replicate E:/godot/qa/mv76-art05-1798671686574. Superseded spatial harness trial E:/godot/qa/mv76-art05-1798671726481 accessed wrapper.runtime in error. Corrected to wrapper.host.runtime in final tests.

Clean import and runs. Both backends passed L01–05 and S01–05 normal phase advance and reduced freeze. Normal lower-right motion over 20 frames, three static patches over eight frames in 30 reduced captures. No pixel changes in y404–495 between versions, no >1 channel step from baseline at two-row UV cuts .55/.70/.95. No visible new seams in reviewed stills. Classic normal round trips, reduced forward shifts and S01 normal roll to Inner via existing Runtime. Other spatial maps sampled at spawn only.

Frame intervals in ms, p50 / p95 original → integrated. Same-process ABBA BAAB per scene in reduced motion, 18 warmup + 60 samples per block, 240 per shader. Fixed simulation 60, vsync disabled, wall clock between post_draw signals. No readbacks during timing.
- GL L01 3.388 / 5.408 → 3.593 / 5.673
- GL S01 1.321 / 3.556 → 1.274 / 3.631
- D3D L01 3.994 / 6.602 → 3.835 / 6.289
- D3D S01 0.788 / 1.833 → 0.754 / 1.410

Small GL L01 cost also seen in first run (+0.091 ms median vs +0.205 here). Shared desktop GPU load varies. These are scene intervals, not GPU-only cost or a guarantee on integrated graphics or higher resolutions.
