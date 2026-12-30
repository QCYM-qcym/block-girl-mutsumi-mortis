# MV60 audio transition regression

Run from the repository root on Windows. Use a fresh alphanumeric label per
run under E:/godot/qa/mv60-audio11-*. The launcher copies only project and
test dependencies, uses private profile directories, and reuses mv30_space009
Win32 desktop isolation with official Godot 4.7.2 headless and Dummy.

    python tests/beta_sprint/mv60_audio11/run.py LABEL1 baseline
    python tests/beta_sprint/mv60_audio11/run.py LABEL2 mix
    python tests/beta_sprint/mv60_audio11/run.py LABEL3
    python tests/beta_sprint/mv46_audio11/summarize.py E:/godot/qa/mv60-audio11-LABEL3

The negative control replaces only the staged AudioDirector with the exact
b90cff71155519c512a0c83b149800dec9a4df35 version. Its exit 1 is expected.
The other modes use the working file. Tested production SHA256
db31cbd129401f684c0fb147f5a31824e6f4bf81fc2bf239f0dd82b4df690ac3.
The head in results.json identifies the parent commit during development.

## Evidence

- base01/run.log failed three mix assertions. During an early transition the
  sum of squared normalized fader gains fell from 0.275 to 0.149. Reversing
  scene direction snapped the world balance. At the 0.36 s result sample
  exploration gain power still measured 0.289.
- mix01 and mix02 passed. Neither early transition dipped below its starting
  gain power. Rapid alternating targets kept equal power and both clocks
  advancing. The outgoing bed was retired at the result sample. In mix02
  Master capture peaked at 0.06374, with zero during music volume zero and
  0.02046 after restore. Master mute was checked via the bus flag. Fader
  power is a control measurement and does not imply constant perceived level.
- ten01/audit.json and run.log cover the actual Shell, fresh progress, both
  chapters and normal exit. The inherited mv46 sampler retains its log prefix.
  All 264 checks passed. See results.json. No runtime warnings or leaks.
  Before base01 the launcher was extended with baseline mode and file hashing.
  Both earlier staged production files were independently hash checked.
- No hardware listening, release export or human QA. Explicit clear remains
  synchronous for unload, reset and quit. A host that clears audio before
  switching contexts cannot crossfade an already stopped stream.
