# MV39 Quality 03 · exported illusion lab

PASS for E:/godot/qa/mv38-00-export01 on f15e62864a54ab208a266993f570b99022f08f25.
Mounted PCK d04387f20da972922b94806df5ec517725db5978c492afd799110cf243d886d9
with pinned official Godot 4.7.2 editor on a private desktop, D3D12 Forward+,
1280x900, Dummy audio. Only game.pck and the external lab.gd are staged.
Windows Python with Pillow. Choose a fresh output folder for each run.

    python -B tests/beta_sprint/mv39_quality03/run.py E:/godot/qa/mv38-00-export01 E:/godot/qa/mv39-quality03-NEW

Evidence E:/godot/qa/mv39-quality03-01 includes process.json, report.json,
run.log, ten original PNGs and overview.jpg. PID 12712 exited 0 with
69 assertion executions, no failures or Godot error/warning lines.
Separate stderr, release EXE, physical input and Human QA not assessed.

Real New Game L01 established a nonempty campaign via default SaveStore in
the isolated profile. Both visits entered the menu shortcut using engine-local
mouse events. Second visit selected B via the real map button. Both maps
went source → F → target (one commit, Goal false) → D → exit (two commits,
Goal true), with settled Presenter and updated guide. Esc paused, settings
preview changed reduced motion, Cancel returned to pause, Main restored
Continue. Memory and file checks at goal, cancel and menu preserved L01.
Primary and backup also matched the baseline after natural exit, both
0b4a4be8e97ea1a500a073b5070d682bc0366f9b2fa2196eda9aa73751aaa0d1.

Both JSON maps and the dynamic factory loaded successfully. The factory
preloads tests/foundation/level/baker_fixture.gd. This export contains its
compiled version and remap. Keep that dependency when filtering exports.
The probe supplies no local fixture or production scripts. Reuses
mv32_quality03.packed and its existing launcher dependencies.
