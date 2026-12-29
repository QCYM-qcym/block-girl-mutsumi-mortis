# MV30 / Owner 02 — S01–S05 delivery consistency audit

Task: MV30_AUTHOR02. Owner: 02 Authoring, read-only resource/registration/package audit.
Branch: `feat/mv30-author02`.
Worktree: `E:/godot/worktrees/mv30-author02`.
Base: `d2dcf255601622e56879d48a1db09d824a831f1b`.
Stage Status: COMPLETE (this scoped audit).
Integration Status: PENDING_00. No merge or production fix is included.

## Reproduce

From this worktree, use a **new** evidence directory:

```powershell
python tests/beta_sprint/mv30_author02/audit.py `
  --build E:/godot/beta-sprint-builds/beta_native_character_menu_20261029_02 `
  --evidence E:/godot/qa/mv30-author02-20261230-audit01 `
  --godot E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe
```

The script refuses an existing evidence directory. It reads the original package,
verifies its identity, receipt, archive and declared bytes, then copies **only
declared project files** into the new evidence directory. Godot runs the existing
`tests/beta_sprint/spatial_formal/shell_catalog.gd` on that copy, headless, with
isolated APPDATA/LOCALAPPDATA/TEMP/TMP. No editor/import process, input injection,
old profile, launcher execution or gameplay save operation is used.

The receipt selects the current `_02` delivery, source
`25b17a5cc8901cfeeeb55d841faed67305e658ad`. Against the audit base, its only
differences are the subsequently added/updated three native-menu delivery docs.
Future deliveries require their actual receipt; this script must not silently
relabel the `_02` package as a newer Build.

## Actual verification — 2026-12-30 Asia/Shanghai

Evidence: `E:/godot/qa/mv30-author02-20261230-audit01/report.json`.

| Scope | Actual result |
| --- | --- |
| Read-only package/source assertions | 5861 checks; failures=[]; exit 0; PASS_WITH_P2 |
| Original package declared bytes/SHA | 1920 files, no missing/changed bytes |
| Manifest kinds | 1768 Git source, 150 existing imports, 1 UID manifest, 1 verified UID cache |
| Committed Build identity / ZIP vs receipt SHA | PASS; ZIP is 166971092 bytes |
| S01–S05 sources vs actual package | All 38 tracked map/wrapper/metadata/registry files included and SHA-identical |
| Resource/preload edges in scoped sources | 82 occurrences resolve to packaged, SHA-identical files |
| Existing formal catalog test | **79 checks PASS**; exit 0; stderr 0 bytes |
| Forbidden evidence/profile/cache classified as Git source | None |
| Original scoped source / declared package bytes after child | changed_sources=[]; changed_build=[] |
| P0 / P1 | None found within the audited scope |

The 5861 checks are mostly file-presence, byte/hash and reference assertions, not
5861 gameplay scenarios. The 79 catalog checks separately exercise the real
catalog, unchanged original five entries, ten-level ordering, five actual
PackedScene/metadata loads, map selection, lifecycle interface, natural next-ID
ordering and the unregistered reserved L06 identity.

Engine: `4.7.2.stable.official.ed1daf0bf` (the isolated official binary, not Steam
4.8). SHA-256:
`c8f0a6bc45a19b33541501e57f6f7cd972ab18453743266339d495cbbe846643`.

## Exact non-blocking packaging finding

**MV30-AUTH02-P2-001 / DOCUMENTATION_PACKAGE_BLOAT**

The existing formal/native packager includes the broad
`docs/beta-sprint/spatial-formal-chapter-01` root. Its segment/suffix filter removes
`evidence`, `receipts`, `profile`, caches and logs, but retains candidate reference
material under other folder names. The `_02` package contains **73**
floating-cube/A1/A2-related documentation/reference files, **1644941 bytes** total.
Every such path is under `project/docs/`. The complete exact path list is in
`report.json -> warnings[0].files`.

Examples:

- `project/docs/beta-sprint/spatial-formal-chapter-01/floating_cube/option_a2_west_view/FloatingCube_A2.blend`
- `project/docs/beta-sprint/spatial-formal-chapter-01/floating_cube/option_a2_west_view/materials/A2.gdshader`
- `project/docs/beta-sprint/spatial-formal-chapter-01/floating_cube/option_a2_west_expanded/materials/A2_EXPANDED.gdshader`
- 24 PNGs plus comparison HTML, scoring JSON and scripts in the same documentation family.

This is optional Build-content cleanup for **00/12**, not evidence that candidate
Art is formally activated: the registration points to the existing maps, all
five map sources match, and the packaged active-source scan found no literal
`res://` reference to those candidate folders. The scan is not a proof about all
possible computed/dynamic references. This audit does not grant candidate Art
approval, remove any source or alter old packages. A future package can use a
narrower documentation allowlist while preserving source/audit records in Git.

## Handoff and limits

Only `tests/beta_sprint/mv30_author02/audit.py` and this README are delivered.
No new assets, dependencies, licenses or production changes. No changes to
Runtime/Foundation/rules/maps/saves/frozen Art/project settings or 00's tree.
Evidence, copied imports, logs and profiles remain exclusively in the external QA
directory, outside the commit.

00 can accept the Owner test commit and run the command with a fresh evidence
name; no Presenter/Host/registry wiring is required. 12 may consider P2-001 when
preparing the next package. GitHub commit/push/remote verification are reported
with their actual full SHA in the final handoff, after this record is committed.

Gameplay playthrough, Solver/state-graph certification, graphical QA and Human QA:
**NOT_RUN** (not this read-only consistency audit). Existing reported passes and
remaining Human QA/Art approval limits are not promoted to new results.
