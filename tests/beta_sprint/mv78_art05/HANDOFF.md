# MV78 / 05 — Surface exit, test only

Base a04f336068c2d997f16ed5c60e5f16562d8b609a. No production wiring. In L01 north the dark locked gate reads first while the white exit diamond fades into bright mist. The start cube has a visible contact edge. Gate pillars overlap at some angles, but changing occlusion risks exposing other information. Prioritize only the existing exit diamond.

Recommend the lighter second trial. If approved, port only the bezel expression and associated color and opacity mixes in capture.gd into the Surface VEIL fragment in gate_light.gd. Keep existing visibility, depth, state, occlusion and Inner behavior. Do not port the test harness. Recheck moving camera, player overlap, world shifts and completion before shipping.

- Heavy outline trial E:/godot/qa/mv78-art05-1798673668122 was too dark in L02 close-up.
- Final E:/godot/qa/mv78-art05-1798673699922 with gl_compatibility and forward_plus subfolders. board.png shows original left and trial right per cell. *_old.png and *_test.png are native viewport captures.
- Reproduce with python -B run.py E:/godot/qa/mv78-art05-NEW then python -B review.py with the same path. Godot 4.7.2 isolated desktop, temporary profile, 960x720, reduced motion, Surface spawn L01–L05, four native orientations. Scene processing held for each pair. Only a duplicate curtain material is changed. All 40 pairs differ only within 48x80 around projected diamond. No script or shader errors. Cold import emitted SVG target canvas scaling warning (import.log line 584). No asset changes.
- Still-image visual recommendation only. Other resolutions, gameplay traversal, dynamic transitions, Inner and human acceptance not assessed.
