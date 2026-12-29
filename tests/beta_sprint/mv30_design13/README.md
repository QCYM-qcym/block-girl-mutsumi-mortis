# Ten-level Chinese guidance — Owner13

Base: `d2dcf255601622e56879d48a1db09d824a831f1b`.
Production delivery is only `game/levels/mutsumi/spatial_chapter/guidance/guide_zh.json`.
No rules, maps, Shell, Runtime, saves or settings are changed. No engine import is needed.

## Identity and integration

The JSON is a flat dictionary, with exactly `{objective, hint, insight}` per key.
Read once with Godot JSON/FileAccess in the integrating UI; handle missing keys with
the existing presentation fallback. Owner00 decides the actual wiring.

- Legacy five: use `level.content.level_id` (`mutsumi_l01` through `mutsumi_l05`),
  which matches their registry IDs. They have no `map_id` property.
- Spatial five: use the wrapper's `map_id` (`world_shift_gate_lab`, etc.).
  These differ from registry IDs such as `spatial_world_shift_gate_lab`.
  The validator derives this relation from the registered scenes/resources.
- Show `objective` during play, `hint` only under the existing hint visibility /
  accessibility policy. Preserve live rejection/permission feedback alongside it.
- Show `insight` only after authoritative completion, e.g. Shell LEVEL_COMPLETE.
  It must not be displayed on entry, Pause, Reset, quit, or a guessed finish.
- The final registry entry is `rubik_spatial_puzzle_01`; its insight closes this
  chapter and summarizes the method. It does not promise a further level or new
  unlock. Keep the current final-level menu/ending transition under Shell ownership.

## Source review and teaching curve

| Order | Real guidance key | Source / teaching intent |
|---|---|---|
| 1 | mutsumi_l01 | batch_01/l01 resource + content_state + P01: basic rolling, world roads, connection, plate/gate; Surface Goal |
| 2 | mutsumi_l02 | batch_01/l02 resource: compare shared landings and world-specific bridge; no plate or view-link requirement added |
| 3 | mutsumi_l03 | batch_01/l03 resource: Surface-specific view connection; hint omits the exact valid quadrant |
| 4 | mutsumi_l04 | batch_02/l04 resource: Inner roads/link then Surface exit; no route sequence given |
| 5 | mutsumi_l05 | batch_02/l05 resource: combine roads/link with existing Surface plate/gate, not an end-of-game claim |
| 6 | world_shift_gate_lab | saved authoring: explicit source Gate, separate Inner Goal, roof nonwalkable; switching alone is not completion |
| 7 | orientation_loop_lab | saved authoring + MapFactory witnesses: same corner / different pose, external Goal; comparing pose is teaching, not a new Goal predicate |
| 8 | face_lock_lab | saved ENTER lock + gated source: post-Roll local-face contact, latch survives departure, reset clears; no direct USE or automatic Shift promised |
| 9 | perspective_fork_lab | authored camera-qualified falls + Host target coloring: yellow means candidate, not eligibility or Goal; no valid quadrant / branch route leaked |
| 10 | rubik_spatial_puzzle_01 | saved lock/gate/fork composition: manual Shift and Inner Goal; no added full-pose Goal or imprint condition |

Spatial evidence sources are under
`experiments/spatial_puzzle_batch_01/maps/authoring/<map_id>/`;
`map_factory.gd` describes existing witnesses, and `host/spatial_lab.gd` provides
the actual marker roles. Legacy resources are under `game/levels/mutsumi/batch_01/`
and `batch_02/`. End sequencing is in `game/shell/level_catalog.gd` and `game_shell.gd`.

Objectives state the destination/task, hints suggest an observation or comparison,
and insights name a transferable relationship. No exact action route, local-face
solution number, or correct Camera quadrant is supplied. This is a source-based
editorial review, not player comprehension QA or a new gameplay acceptance run.

## Validation

Run from any directory with Python (standard library only):

```powershell
python tests/beta_sprint/mv30_design13/check_guidance.py --evidence E:/godot/qa/mv30-design13-<unique-run>
```

The output directory must be new. Checks derive ten real identities from the two
Shell catalogs and their actual scene/resource bindings, require exact coverage,
reject duplicate JSON keys, enforce the three-field contract and Unicode code-point
limits (32/42/42, punctuation and Latin letters included), check the terminal entry,
and reject explicit route/solution tokens in the hints. The report records source
hashes, ID mappings, string lengths and limits. Semantic correctness is documented
by the source review above; a token scan cannot prove every possible spoiler absent.

No graphical layout, Godot loading, new wiring, Human QA or 4.7.2 Runtime test is
claimed. All wording is original; no external component or asset is introduced.
