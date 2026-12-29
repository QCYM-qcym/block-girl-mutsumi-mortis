# MV30 UI07 — chapter navigation and menu finish

Owner07; base d2dcf255601622e56879d48a1db09d824a831f1b.
Worktree E:/godot/worktrees/mv30-ui07; branch feat/mv30-ui07.

## Actual code

- menu_view.gd: chapter summary dividers, main progress/last level when supplied, recent playable focus+scroll, explicit final-level journey ending/catalog return, original save retry/IDs/action/overlay gating. Additional00 request implements144×44 pause glass/light label+icon via local MenuRow; visual_01 remains frozen.
- menu_row.gd: completed check / locked outline / recent rail with accompanying state text; optional floating glass row for the shortcut over dark character clothing. Native Button events/motion/reduced-motion still inherited.
- New chapter_catalog.gd / chapter_progress.gd: read-only presentation grouping/fractions and native nonfocusable chapter divider. Current catalog first5 plus spatial_01 five; no new maps, unlock calculations, save reads/writes, runtime permission or puzzle rules.
- No background/character/Palette/project/approved artwork/HUD/Runtime/Foundation edits. Pause is the only additionally authorized gameplay entry style change.

## Required00 wiring (not performed here)

In game/shell/game_shell.gd `_render_state`, pass the existing controller-owned catalog rows (including actual available flag):

| Screen | Additional view payload |
| --- | --- |
| main | entries, unlocked, completed, recent |
| select | recent (other three already provided) |
| complete | entries, current_id (or explicit is_final_level), completed/unlocked/recent if desired |

Keep existing can_continue/writable/saved/has_next booleans. Never derive is_final_level merely from has_next=false: an unavailable next scene is not the journey's final identity. Current first5/spatial5 IDs and order remain unchanged. Without new fields the existing main/complete behavior is retained; select chapter grouping/status already works from existing fields. This is view-contract testing, not completed-playthrough/Save acceptance.

For the00-owned shortcut in game/shell/game_feel_host.gd, call `lab_entry.set_floating_surface(true)` after construction. Host's later surface-world dark-ink override will no longer erase floating row contrast. Existing shortcut action stays untouched. The before/after fixture reproduces its960×720 bottom-right clothing location; actual Host activation is PENDING_00.

## Verification/evidence

Actual engine E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe,4.7.2.stable.official.ed1daf0bf.
Fresh evidence roots are E:/godot/qa/mv30-ui07-*; player profiles remain external and isolated. Final execution receipt/full SHA binding is written externally after commit and reported in the current task final handoff. Run with `python tests/beta_sprint/mv30_ui07/run.py E:/godot/qa/mv30-ui07-unique-name` and add `--render` for Forward+.

Latest test code:40 headless checks;726 actual Windows/NVIDIA D3D12 Forward+ capture checks,38 original PNGs over1920×1080,1280×720,960×720, both worlds, main/select/transition/final-unsaved/pause, plus floating contrast fixture. Each capture records offscreen30000,30000, nonfocusable=true, GUI input disabled; launcher requests minimized/hidden startup and uses isolated APPDATA/LOCALAPPDATA, Dummy audio. No external OS input. Engine exit/stderr/source drift recorded by runner; final exact runs referenced in the external delivery receipt.

Real RED: original view failed7 requested navigation/progress assertions; added pause contract failed3 checks on4.7.2 before implementation. Earlier failures preserved: first4.8 render2 clipped detail texts; first pause setup reached initial legacy Row without set_palette (guarded);4.7 test harness used unsupported Dictionary.from_keys (replaced). Early606-check UI screenshots had initialization-reset isolation flags; their isolation claim is withdrawn, not relabeled or overwritten. Isolation assertions and launcher gate now make726-check runs the acceptable evidence. No positive gameplay Goal/state/save injection claimed.

Source review found no blocking production issue; one Important isolation-evidence defect fixed with actual-window assertions/new evidence, one Minor missing floating wiring note addressed here/README. Review was read-only; no reviewer GUI/test rerun. Visual inspection covered final Forward+ main/pause/floating and representative catalog/end pages;38 PNG hashes are independently checked. No formal user Human QA or integrated full-game regression implied.

Stage: Owner presentation implemented and locally verified. Integration/data wiring/actual Host floating activation and Human acceptance: PENDING_00 / NOT_RUN as applicable. Only normal Owner branch Push, no integration/main/tag/release changes. Commit/remote full SHA and independent verification time are supplied after publication in the final chat handoff.
