# MV49 Quality 03 · packed vs source

Owner PASS on 60f0f8b3c287740fb0cc20a4075fa4ad318e2b4d. Export
E:/godot/qa/mv49-00-export01, PCK SHA256
4111042c8b82e2a68513b6c3b76c988991dae36968b674a1aaf72718dc420d63.
Official 4.7.2 editor, D3D12 Forward+, RTX 5060 Ti, fixed 60 simulation ticks.
Windows Python with Pillow. From this baseline with this test directory added:

    python -B tests/beta_sprint/mv49_quality03/run.py E:/godot/qa/mv49-00-export01 E:/godot/qa/mv49-quality03-NEW
    python -B tests/beta_sprint/mv49_quality03/compare.py E:/godot/qa/mv49-quality03-NEW

Use a new directory for each run. Evidence E:/godot/qa/mv49-quality03-01
includes comparison.json and separate pack/ and source/ process.json, run.log,
report.json, PNGs and profiles. Source editor import only. The pack mount
uses mv32_quality03 and contains only game.pck and the external probe.
No changes to the original export. Both processes use private Windows desktops,
internal events and a test-only unlocked profile for direct level selection.

- Pack PID 29212 and source PID 24796 each passed the same 120 assertions.
  Both exited 0. No Godot runtime errors or warnings, no source import diagnostics.
  Six measurement rows identical. Ten frame pairs matched dimensions and RGB.
- In both worlds at 900×700 and 960×720, model switching loaded WAKABA
  (49 MeshInstance3D nodes) and MORTIS (76). Turn and lean set motion targets.
  Settings wheel reached 308 and 288 respectively, then returned to zero.
  Wheel down left values intact. Preview changed input hints. Cancel restored
  options, world and file hash. Apply/Cancel stayed within the small viewport.
- At 900×700, apply enhanced mode and use level selection. L01 W three times
  and S01 H then D showed matching two-line clues without clipping.
  H hid the S01 strip and cleared the extra line. Pause returned to menu.
- No observed packaging differences in scope. Exact pixels are a local comparison
  on this device, not a cross-GPU expectation. No native release EXE, actual
  audio, OS input, full campaign or human acceptance. Separate stderr unavailable.
