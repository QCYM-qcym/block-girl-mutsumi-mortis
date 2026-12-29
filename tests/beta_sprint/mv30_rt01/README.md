# MV30 / Runtime Owner01 — S01–S05 feedback audit

Date:2026-12-30 Asia/Shanghai. Base:`d2dcf255601622e56879d48a1db09d824a831f1b`. Branch:`feat/mv30-rt01`. Worktree:`E:/godot/worktrees/mv30-rt01`.

This delivery adds tests only. Runtime/Foundation, puzzles, maps, saves, frozen Art, project settings and the Integration worktree are unchanged. No new framework, graph search, UI implementation, external input, GUI or player-profile access. Runtime state changes only through official actions/Reset/completion in isolated test instances; getters and refused actions are verified to have no authoritative side effect.

## Run

From this worktree, supply a **new, nonexistent** evidence directory for each command:

```powershell
python tests/beta_sprint/mv30_rt01/run.py runtime_feedback --evidence E:/godot/qa/mv30-rt01-feedback-new
python tests/beta_sprint/mv30_rt01/run.py cardinal_queries --evidence E:/godot/qa/mv30-rt01-cardinal-new
python tests/beta_sprint/mv30_rt01/run.py formal_feedback --evidence E:/godot/qa/mv30-rt01-formal-new --font-cache E:/godot/worktrees/bg-formal01/.godot/imported
```

The default executable is the separately delivered official4.7.2 engine at `E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe`. Its measured SHA256 is `ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424`; each GDScript checks major/minor/patch. Steam4.8 is not used as a substitute for this baseline.

`formal_feedback` reuses only the two approved Noto font caches named by the unchanged `.ttf.import` descriptors. It records source/destination/digests and refuses to replace different existing bytes. `--font-cache` is unnecessary when both exact caches already exist in this worktree. No Editor import, project upgrade, global cache/config change or cache submission is performed. Audio uses the Dummy driver. Profiles and raw reports stay under the external evidence directory, never old QA saves. Guards are cooperative normal exits, not hard wall-clock or forced-kill protection.

## Final measured checks

| Case | Checks | Evidence directory |
|---|---:|---|
| Runtime, semantic feedback, getters, rejection/commit integrity and all five authored Goals |2722/2722|`E:/godot/qa/mv30-rt01-feedback-final`|
| Public cardinal API, four Cameras, Surface/available Inner states, Busy and late completion |1303/1303|`E:/godot/qa/mv30-rt01-cardinal-final`|
| Actual formal Wrapper, natural Host completion, read-only HUD DTO and bound label text |46/46|`E:/godot/qa/mv30-rt01-formal-final`|

Total:**4071 checks,0 failures**. All three processes exited0, stderr empty, source_drift=[], cache_drift=[], doubles=[]. Runtime audit records179 attempts at authored witness-prefix states. Cardinal audit records128 public input attempts without a private mapping seam. Formal observations cover all five map bindings, actual locked-gate/edge/wrong-camera messages and wrong-face arrivals. Exact commands, engine/source hashes, PID and UTC timestamps are in each process.json. Earlier discovery runs are preserved separately, not added to the final check total.

Logical tests complete only a token/generation/is_global captured from the native transition_started signal through `get_pending_identity` / `finish_transition`; they never assign Session state or fake a commit. The separate formal test waits for the actual Host/Presenter lifecycle and never supplies completion itself. It reads actual Label text in a headless SceneTree; this is **not** visual, physical-keyboard or Human QA acceptance.

## Reproduced player-facing gap: MV30-RT01-FEEDBACK-01

Severity:P2, reason explanation; no reproduced P0/P1 permission failure in the exercised scope.

At the spawn of **S02 六面回环** and **S04 视角岔路**, submit the same semantic action as Space, `{"kind":1}`. Native Runtime returns REJECTED, `rejection_code=1400` (`ValidationCode.NO_SHIFT_MAPPING`), changed=false, no transition/commit, unchanged StateKey. The public event correctly preserves this native result but uses `ACTION_FEEDBACK / UNCLASSIFIED_REJECTION`. The actual formal Wrapper DTO and bound HUD Label show **“当前操作未成立”**.

The Runtime audit reproduced the same1400/category in eight witness-prefix samples across those two maps (seven unique StateKeys: the S04 no-op Camera prefix duplicates its spawn). The formal Host test independently reproduced the two spawn cases and their actual label text, using the current production chain:

`Runtime result -> Fall.description -> Facade.game_feel_event -> Host._on_event/_update_status -> Wrapper.get_hint_presentation -> HUD.sync`.

Thus the input is processed and refused for a specific valid reason, but the user receives no reason-specific explanation. This can encourage repeatedly pressing Space or searching for an activation condition. It is **not** evidence that a legal road was refused, that a state is an unrecoverable softlock, or that the player actually misunderstood it. All five existing authored Goal routes remained reachable.

### Safe integration suggestion for00

At the existing read-only feedback presentation boundary, match **native REJECTED + action.kind==SHIFT_WORLD + rejection_code==NO_SHIFT_MAPPING** and display a contextual explanation such as **“此处没有对应的转换落脚面”**. Preserve the native status/code/issues/reason envelope. Do not call another legality query, infer a road from meshes, change Runtime classification/contracts, simulate a transition, or tell users to find a marked gate that these two maps may not contain. Keep the current scope/event identity fencing, and clear any stored feedback on Reset/load/unload.

The minimal shared edit belongs to00's Host/Wrapper feedback mapping; this Owner delivery does not implement it. Re-run `formal_feedback` after such a UI-only change: it checks native behavior and DTO/label agreement without pinning the generic Chinese text as a desired outcome. A Runtime category change would require explicit contract/expectation review, rather than silently updating these baseline assertions.

## Other verified integration constraints

- S01 missing gate:2010/WORLD_NOT_ALLOWED. S03/S05 locked gate:2011/MECHANISM_LOCKED. Wrong Fall Camera:2101/CAMERA_NOT_ALLOWED. Ordinary empty road:2000/EDGE. These remain distinct, without authoritative movement on rejection.
- A legal Roll to the wrong contact face in S03/S05 is APPLIED, but the authoritative mechanism state remains inactive; neutral/empty feedback is observed. Mechanism visuals should consume committed `mechanism_states` rather than treat any successful Roll as activation. This is a proven binding constraint, not a second reported gameplay defect.
- Actual snapshot copies cannot mutate authoritative state/level. Camera leaves physical player/world orientations unchanged. Busy/Pause does not masquerade as Edge. Accepted semantic actions commit once; stale duplicate completion is ignored. All four cardinal axes remain expressible/opposite in the exercised Camera/layer groups; permissions still come from the official Kernel.

## Limits and handoff

No complete state graph, exhaustive softlock proof, rendering/readability check, new package, ten-level progression or Human QA was run.03/08/00 retain those responsibilities. No Art or music was generated/downloaded. The measured engine differs from historical Steam build hashes; all new conclusions bind to the explicit official engine hash above.

Only `tests/beta_sprint/mv30_rt01/**` is submitted. Raw evidence and profiles remain in new `E:/godot/qa/mv30-rt01-*` directories.00 may consume this Owner commit normally and run the same tests; this Owner does not merge into Integration/main or create tags. Exact Commit/Push/remote SHA verification is supplied in the delivery message after the real Git operations.

Independent read-only review:0 Critical,0 Important; ready for tests-only handoff. Deferred Minor:the runner's short module header summarizes external writes but omits the two ignored local font-cache copies; the detailed behavior above and process receipts explicitly record those authorized copies. No executable change was made after the final verification.
