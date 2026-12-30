# MV79 Art05 / exit keyline regression

Base 23b01104e83390283e41f811c5e4eae8397e319f. Tests only. No installation required.
Run python -B run.py E:/godot/qa/mv79-art05-NEW then python -B review.py with the same directory. Requires Godot 4.7.2 at the pinned path, Windows private desktop and Pillow. Uses the L05 route from five_level_3d/test_gameplay.gd with native mover and view calls, no OS events.

Evidence E:/godot/qa/mv79-art05-1798674583934 under gl_compatibility and forward_plus, states.csv, review.png and native captures. Both runs at 960x720, fixed simulation 60, normal motion. Each covered 864 rendered frames, 120 turning, 100 shifting, 124 exit occluded (overlap possible). Zero visibility mismatches. Four world shifts, one connection turn plus full orbit beyond the gate, landing at (13,0) with graph complete and exit complete. Reviewed motion and entry samples show the existing faded stone arch but no diamond over the rolling actor. Uniform unload frame and freed light node. No script/shader errors. Initial probe expected idle after completion, corrected to complete in test only and reran both backends.

Scope limited to L05 standalone level. Per-frame checks concern visibility and state, pixels inspected at sampled frames. Shell results, other resolutions, other levels and reduced motion NOT_RUN.
