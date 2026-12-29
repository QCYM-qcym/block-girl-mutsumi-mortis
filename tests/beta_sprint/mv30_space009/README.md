# MV30 Space009 camera readability audit

Owner009. Base d2dcf255601622e56879d48a1db09d824a831f1b. Only this test directory changes.
No production/Runtime/Foundation/map/A2/project settings/save changes.

## Reproduction

Requires Windows, Python standard library, Godot 4.7.2. From repository root:

    python -X utf8 tests/beta_sprint/mv30_space009/run_isolated.py --engine E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe --output E:/godot/qa/mv30-space009-NEW
    python -X utf8 tests/beta_sprint/mv30_space009/analyze.py E:/godot/qa/mv30-space009-NEW

Output MUST be new. Runner imports only an evidence-local project copy, creates a private Windows desktop and never switches to it. No external input, window activation or save seeding. Audio uses Dummy. Timeout terminates only its owned process. No third-party packages/assets added.

## Coverage

Actual spatial_level wrapper, Host, Runtime and HUD. First shipped solution witness per S01-S05, plus all four legal camera actions at each stable checkpoint. Natural completion only, no manual finish or state writes. Original full state must be restored after each sweep.

27 checkpoints x 2 actual viewport sizes (960x720 / 1280x720) x 4 views = 216 screenshots. Active worlds encountered along real shifts. Diagnostic metrics: walkable-face projected corners, back-facing normals, center ray versus visible mesh AABBs, center versus HUD rectangles. Report binds state keys and frames. Analyzer validates full matrices and screenshot presence and creates gallery.html.

These proxies do NOT prove pixel-perfect visibility, every reachable state, alternate solutions, navigation edges, fall permission or Human QA. Player visibility flags refer to its support face, not avatar. HUD rectangles may include transparent areas. Label3D overlap needs image review.

## Executed results

Evidence: E:/godot/qa/mv30-space009-run02/
Engine 4.7.2.stable.official.ed1daf0bf; Windows private desktop; OpenGL 3.3 Compatibility / NVIDIA GeForce RTX 5060 Ti.
1429 checks, 0 failures, 216 captured PNGs; analyzer PASS. No sampled face-corner clipping, back-facing walkable faces, center occluders or HUD-center overlaps.
Configured Forward Plus/D3D12: NOT_RUN. Foreground input/Human QA: NOT_RUN.
run01 stopped on harness type inference; explicit Vector3 corrected it. run02 is the passing complete run.

## Findings

1. S01 visual observation: world_shift_gate_lab_step00_960x720_q0.png shows the conversion-point label overlapping the actor's upper face region. spatial_lab.gd _build_action_markers anchors labels to the same support region as the actor. Center-ray/HUD checks do not detect this Label3D overlap. Refer presentation-only offset/decluttering to UI/Art; do not move map geometry or change permissions.

2. S04 interpretation risk, not demonstrated user failure: perspective_fork_lab_step00_960x720_q1.png and q2.png show separate islands whose roles depend on small forward-edge, F-edge and GOAL labels. The quadrant changes the whole composition; visible proximity is not a legal edge. Host colors top-face roles, whereas authored face IDs and formal perspective-fall rules determine traversability. Human QA should verify players can distinguish source/landing/exit. Do not authorize A2 or manufacture connectivity.

3. Framing limitation: spatial_lab.gd _build_geometry uses visible cube CENTER bounds, center+UP, and clamp(max(x,z)*1.5+6,10,40). core_lab.gd _place_camera places the orthographic camera 25 units along its basis normal. This ignores full cube extents, label bounds and HUD safe area. Current sampled layouts fit both sizes; future taller/broader maps or overlays need revalidation. This is not a proven clipping defect in current frames.

4. Four-view interpretation: foundation/game_feel/view_contract.gd defines fixed RIGHT/DOWN bases. Screen overlap does not prove adjacency. This test observes formal camera transitions and does not invent edges.

## Handoff

Stage COMPLETE for first-witness audit/tooling; Integration PENDING_00; Human QA NOT_RUN. Cherry-pick this owner commit; no production wiring needed. Run commands against integration SHA in a new evidence directory. No dependencies on concurrent Art/UI branches. Rerun after their modules are wired because this evidence covers the pre-wiring baseline only.
Evidence/screenshots/imported copy are external to Git. Final handoff provides owner commit and independently verified remote SHA; base above is not the delivered commit.
