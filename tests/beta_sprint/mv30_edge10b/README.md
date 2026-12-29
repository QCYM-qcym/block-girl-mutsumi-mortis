# MV30 / 10B formal spatial feedback audit

Owner: 10B. Base: `d2dcf255601622e56879d48a1db09d824a831f1b`.
Branch: `feat/mv30-edge10b`. Worktree: `E:/godot/worktrees/mv30-edge10b`.

## Run

```powershell
python tests/beta_sprint/mv30_edge10b/run.py
```

The optional first argument selects an engine executable. Default is the isolated
4.7.2 stable tool at `E:/godot/tools/mv30-godot/4.7.2-stable/engine/`.
Each run creates a fresh `E:/godot/qa/mv30-edge10b-TIMESTAMP` directory with its
execution copy, isolated user profile, source hashes, engine hash, process ID,
stdout/stderr and report. Existing evidence is never overwritten.

The execution copy uses only original tracked Foundation/Game/Experiment/Production
files and the two test files. The generated script class cache replaces editor
discovery, not game logic. Only the copy has a minimal project configuration.
There is no editor import, system input, foreground window, user save access or
change to the original project configuration. No new resources or third-party
components are introduced.

## Actual path under test

Saved authoring → official Map Factory/Baker → Runtime Facade → existing spatial
Host → shared Presenter → existing Edge/Recoil sampler and real Node3D actor.
Actions use `request_move` or `request_action`. The real Host advances natural
frames and finishes its captured native transition; tests never assign gameplay
state, manufacture events or call `finish_transition` directly. `doubles=[]`.

The matrix covers four camera quadrants, four input directions, and four witness
prefixes on the Gate map, including actual Surface and Inner. Edge retries and
post-completion held attempts must stay latched; full state, commit count and
visual rest are checked. All five saved maps receive real invalid Shift actions;
the Face Lock and combined maps also use the real wrong-face route. Distinct
mechanism/world refusals must not emit Edge cues. Actual Roll, Fall, Camera,
world switch, Reset and Pause exercise preemption/freeze; a Busy Roll refusal
must not become Edge. A same-camera no-op is distinguished from a camera change.

## Evidence qualifications

This is a headless automated integration audit, not Graphical QA or Human QA.
Natural actor transforms establish motion and exact rest, not subjective visual
readability, audio quality, final model floor contact or window/HUD appearance.
Those remain NOT_RUN in this task's background-only execution.

Historical attempts are retained outside the repo:

- `mv30-edge10b-20261230-022852`: Steam 4.8, 120 synchronous retries per edge,
  external 200-second timeout; no complete report. Not a behavioral failure or PASS.
- `mv30-edge10b-20261230-023232`: 4.7.2, 476 assertions, one harness assertion
  failure. Camera test requested hardcoded quadrant 1, equal to the map's authored
  initial view. Native result was a no-op; the expectation that it must cancel was
  invalid. The test now verifies both no-op retention and an actually changed view.
- `mv30-edge10b-20261230-023542`: all 483 functional assertions passed, but the
  strict runner failed on six ObjectDB leaks at immediate process exit.
- `mv30-edge10b-20261230-023822`: focused verbose tail diagnosis identified the
  six objects as WAV streams/playbacks, not 10B objects. No production fix made.
- `mv30-edge10b-20261230-023841`: focused tail, 24 assertions, empty stderr and
  exit 0 after allowing 0.3 seconds for AudioServer's asynchronous retirement
  after the Host is freed. This is tail-only, not the full matrix.

No 10B production regression has been established by those failures. Production
modules are deliberately unchanged. Final fresh results and evidence hashes are
recorded in `RESULT.json` after the complete run.

## 00 handoff / wiring

This change adds a repeatable audit only: no new production wiring is required.
00 can review/cherry-pick the Owner commit and execute the command on the pinned
base or its candidate. Shared Host/Presenter, Runtime, rules, saves, project
settings and frozen art have zero production delta. Integration is PENDING_00;
the test result does not grant release or Human QA acceptance.
