# MV30_CONTENT06_HINTS_READY

Owner:06. Base:`d2dcf255601622e56879d48a1db09d824a831f1b`. Branch:`feat/mv30-content06`. Worktree:`E:/godot/worktrees/mv30-content06`.

## Result

L01–L05 retain authored spawn objectives and WASD/Space/Q/E/drag semantics. Context now follows the current world, entrance alignment and actual plate/door state. Revisiting a shore/entrance restores the relevant cue; L02/L05's isolated Inner spawn offers the legal world return. Pending roll/shift/view and Goal immediately remove obsolete action cues; new cues fade in. Context no longer prescribes EAST or a route. At the active connection it acknowledges native activation; after L03's crossing it acknowledges the far shore. Pressed plate and past-gate observations no longer direct players back to an already-completed step.

Only production changes:

- `game/levels/mutsumi/batch_01/content_hints.gd`
- `game/levels/mutsumi/batch_02/batch_02_hints.gd`

Test/verification files are wholly under `tests/beta_sprint/mv30_content06/`. Batch02 now derives from ContentHints for shared current-state/transition presentation, while keeping its own authored shore contexts. Deliver both scripts together. No new public API or scene wiring is required: existing ContentLevel and Batch02Level constructors, update/objective/reset and HUD consumers remain compatible. No imported sidecars, dependencies or assets are added.

Puzzle data, L06, Runtime/Foundation/Kernel/Safety, Save, frozen art, project settings, existing tests and prior evidence: NONE changed.00 worktree was never written or run by this line. The dedicated source worktree was not imported or run by Godot; required scripts/resources were copied byte-for-byte to fresh evidence projects. Only headless processes, no external input, no user windows or old QA packages.

## Actual tests

Engine:`4.7.2.stable.official.ed1daf0bf`. The00-provided archive's SHA512 matched its adjacent SHA512-SUMS file; extracted privately under `E:/godot/qa/mv30-content06-engine-ee4bf296/`. No reliance on Steam4.8 and no shared engine-directory modification.

| Final native run | Actual result |
| --- | --- |
| `E:/godot/qa/mv30-content06-review-green-01` PID3112 | **506 checks,0 failures**, five original timed-API routes reach Surface Goal, per-route Reset, real-state world/view matrices, pending transitions, no hint-driven Runtime mutation |
| `E:/godot/qa/mv30-content06-review-p01-01` PID24976 | Original unchanged **31 checks**,108 reachable/108 solvable |
| `E:/godot/qa/mv30-content06-review-batch02-01` PID1724 | Original unchanged **45 checks**, L04 72/72 and L05 100/100 solvable, minimumShift2/4 unchanged |

All three exit0 and empty stderr. `run.py` records actual PID, engine SHA, source-consumed SHA, command, exit and original log hashes. EVIDENCE_INDEX lists the actual reports and provenance. State-matrix fixtures are explicit native supported-cell states; timed routes separately use original press/release/tick. They are not a formal Shell or natural-external-input playthrough claim.

Pre-fix RED03 PID22792:499 checks/80 failures. Earlier RED01/02 are retained with fixture corrections documented in README. First GREEN499 passed. Independent read-only review then found one consequential L03 far-shore stale-objective issue: dedicated RED PID27604,506 checks/4 failures, fixed by native-position content observation and final GREEN506. This is one review fix pass; no remaining actionable review finding. Earlier runs remain unmodified.

Graphical layout/fade appearance, Human QA, complete Shell/unlock/Save/Continue/ten-level integration, L06 and the full repository test matrix: **NOT_RUN**. Current task explicitly requests targeted validation; no approval or gameplay acceptance is inferred for those layers. Existing Runtime diagnostic/feedback and HUD layout were not edited.00 should perform focused integrated smoke/Human checks in its new candidate.

## Integration / Git delivery

Stage:COMPLETE for the scoped hint changes. Integration:PENDING_00.00 can cherry-pick the single commit containing this HANDOFF, then smoke L01–L05 in the normal Shell. No project setting, input mapping, data migration or additional registry is needed. Integrate both production scripts atomically; tests are independently rerunnable with the runner's `--godot`, `--case`, `--out` arguments. Every evidence output directory must be new.

The exact local commit, normal push outcome, independently queried remote SHA and final CLEAN status are reported in the final chat receipt after performing them; this file does not fabricate a self-referential commit SHA or predeclare a successful push. Read the containing commit using `git log -1 --format=%H -- tests/beta_sprint/mv30_content06/HANDOFF.md`.

Remote:`https://github.com/QCYM-qcym/block-girl-mutsumi-mortis.git`. Unique target:`refs/heads/feat/mv30-content06`. No main, release tags, force-push, integration merge or history rewrite. Base history was already reachable from existing origin refs before this stage; audit the new commit's objects before publishing. Evidence projects, profiles, binaries and caches remain local under QA and are excluded from the Git stage.
