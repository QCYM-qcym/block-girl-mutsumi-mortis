# MV30 Content06 — state-aware L01–L05 hints

Base: d2dcf255601622e56879d48a1db09d824a831f1b. Owner branch: feat/mv30-content06.

Scope: only batch_01/content_hints.gd, batch_02/batch_02_hints.gd and this test directory. Keep puzzle data, L06, Runtime/Foundation, Save, project settings, approved art and existing evidence unchanged. No user-window operations or external input. Evidence uses a new E:/godot/qa/mv30-content06-* directory.

Design: preserve the existing update/objective/reset API and WASD/Space/Q/E/drag meanings. Derive contextual cues from current world/cell and native link/plate/door state; hide action cues during pending transitions and immediately replace stale cues. Keep short observations instead of naming EAST or prescribing a route. Batch02 retains its local shore contexts and shares presentation lifecycle with ContentHints. Existing start intent remains the authored text.

Approaches: changing Runtime feedback is outside ownership; replacing authored puzzles would violate scope. Selected: two local hint scripts, using existing native state without writes or a second movement evaluator. The autonomous task already specifies this scope; no additional design approval or unrelated design-file writes.

Plan / ledger:

1. Verify clean dedicated worktree at the exact base; read AGENTS and workflow. DONE.
2. Run original P01 as baseline in a separate headless project; write focused real-state tests and retain RED before hint changes. DONE: PID21252 baseline31 checks,108/108; final RED03 PID22792,499 checks/80 failures. RED01/02 retained as earlier fixture revisions; removed unsupported Inner Goal fixtures forL02/L04 and corrected the test to avoid prescribing reconnection from the far shore, before production edits.
3. Implement minimal contextual hints; retain GREEN, natural timed-API route checks and original P01/Batch02 regressions. DONE: GREEN01 PID26648,499/0; P01 PID26464,31/0; Batch02 PID22236,45/0, unchanged topology72/72 and100/100, minimumShift2/4.
4. Review actual diff and state-mutation boundaries; verify protected tracked bytes and permitted paths, commit and normal-push only this branch; verify remote SHA and hand off to00. Final results in HANDOFF.md and EVIDENCE_INDEX.json.

Final review: read-only mv30_hint_review found one Important: L03's far shore still reused its initial connection objective. Added current-position and real timed-crossing RED assertions (PID27604,506 checks/4 failures), then a minimal authored-platform-membership observation. Final GREEN PID3112,506/0; original P01 PID24976,31/0; Batch02 PID1724,45/0, all zero stderr. No Critical/Minor; the single Important is resolved by this RED/GREEN fix pass. Review declined graphical/Human/Shell/old saves/L06 and not-yet-performed Git delivery; those boundaries are reported in HANDOFF, with Git delivery verified separately.

Rulings: all new plan/ledger/test/handoff files live in the explicitly allowed test root instead of skill-default docs/. The task explicitly requests autonomous execution, so proceed within this fixed design/scope without additional approval gates. One final read-only subagent reviews the complete diff as required by executing-plans; no extra user threads, tasks or timers. Preserve branch/worktree for00 rather than merging or deleting it. Existing authored spawn intent stays unchanged; local contextual sentences are shorter and do not name the solution view.

Test contract: focused tests use real ContentState/Movement/Perspective and production resources. State matrices are explicit fixtures, not playthroughs. Separate timed-API routes use native press/release/tick, never external input, forced commits or a solver. This is headless hint/runtime-consumer validation, not full Shell/graphical/Human QA.

Runner copies only required native scripts/resources into a new evidence project and writes a minimal test-only project.godot there. It does not import/run the source worktree or edit00. All engine/user/cache files stay inside evidence. Use Godot4.7.2 for authoritative checks; no dependencies installed.

```powershell
python tests/beta_sprint/mv30_content06/run.py --godot <absolute-exe> --case hints --out E:/godot/qa/mv30-content06-<unique-id>
```

Other cases: p01 (unchanged original31-check suite), batch02 (unchanged original45-check suite). Every output directory must be new. Reports bind PID, exact engine, consumed file SHA, raw output and process exit. Existing art fonts are not copied or needed.
