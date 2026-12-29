# MV30 QA08 — native menu evidence audit

Status: PARTIAL. Human QA: NOT_RUN. No OS input, user window operation, save modification or new gameplay execution.

Owner branch: feat/mv30-qa08. Base: d2dcf255601622e56879d48a1db09d824a831f1b. Worktree: E:/godot/worktrees/mv30-qa08. Only tests/beta_sprint/mv30_qa08/ is changed. Production changes: NONE.

## Independent read-only checks

Target package: E:/godot/beta-sprint-builds/beta_native_character_menu_20261029_02.

Actual source: **25b17a5cc8901cfeeeb55d841faed67305e658ad**, not the current development HEAD. All 1920 manifest files match sizes/SHA-256, and all 1768 git_source blobs match that source commit. Ten unique catalog entries have existing scene and metadata files (L01–L05 then S01–S05). This is file availability, not ten runtime entry or unlock PASS.

New evidence: E:/godot/qa/mv30-qa08-20261229T182643358Z/audit.json. The reproducible audit uses only Python standard libraries, Git read commands, exclusive new output creation and read-only access to the target. No third-party asset/library added.

Historical graphical evidence reviewed: E:/godot/qa/native_package02_graphical_20261029_01. Its process receipt names this exact package, Godot engine path, isolated save and native test script; BUILD_RECEIPT.json binds it to the above source. Independently checked all 23 PNG dimensions against the capture viewport records and recorded current SHA-256 hashes. These hashes seal the evidence as encountered today, not proof of historical capture immutability. Historical 144 graphical checks are Owner evidence, not rerun or Human QA.

Images actually inspected: 000 main Surface 1920×1080; 009 settings Surface 1280×720; 014 main Surface 960×720; 017 settings Inner 960×720; 019 catalog footer 960×720; 021 real L01 pause; 022 real L01 pause settings. Remaining images only received file/dimension checks. No blanket three-size interaction PASS.

## Prioritized actual findings for 00 / 07

### MV30-QA08-01 — P2: experimental entry loses contrast at 960×720

- Source: 25b17a5cc8901cfeeeb55d841faed67305e658ad. Screen: Surface main menu.
- Evidence/reproduction scene: 014_main_surface_960x720.png. The lower-right “错视实验” dark text lies on the avatar's dark clothing. Its label is difficult to distinguish from the illustration. At 1920×1080 (000) the same text sits on the light floor and is readable.
- Expected: the entry remains recognizable regardless of character footprint at a supported size. Actual: the background assumption breaks at narrow width. The circle itself remains visible; no claim of unclickability.
- Implementation corroboration: game/shell/game_feel_host.gd, _sync_presentation(), explicitly assigns dark Surface ink with the comment that the shortcut sits on a bright floor. The observed 960 screenshot contradicts that positioning assumption.
- Owner: 07; shared host wiring via 00. Fix within existing art direction: give the shortcut a stable readable backing or responsive placement/ink. Do not alter the avatar asset or puzzle.
- Retest: actual 960×720 and 1280×720 Surface/Inner, idle/turn/lean, high contrast, visible focus and click; confirm experiment navigation and return. Current occurrence: one stored narrow screenshot, supported by one wide comparison; new-process reproduction NOT_RUN.

### MV30-QA08-02 — P2: underlying gameplay HUD bleeds through pause/settings

- Source: same. Level: L01.
- Evidence/reproduction scene: 021_real_L01_pause.png and 022_real_L01_pause_settings.png, both 960×720. Gameplay level title, world label and hint text remain visible behind the pause title/level subtitle and the settings heading/master-volume area.
- Expected: modal labels read independently of the paused HUD. Actual: stacked text competes within the left panel. Continue, Reset and settings buttons remain identifiable in the inspected image; no evidence of a P1 input block.
- Owner: 07; coordinate HUD visibility with 00. Use modal backing or temporarily suppress underlying HUD, restoring it after Resume/Cancel. Preserve paused game state and approved colors.
- Retest: Pause → Settings → Cancel → Resume; verify HUD restoration, unchanged game state, keyboard focus and Settings persistence at all three sizes. Current occurrence: two stored states from one historical session; fresh interaction NOT_RUN.

These two visual issues should be corrected before the next visual acceptance round. They do not establish a gameplay softlock or justify changing rules. No P0/P1 confirmed in this audit; runtime softlocks/shortcuts remain NOT_ASSESSED, not zero. The existing timed-launch ObjectDB warning remains a separate historical P2 backlog item, not independently reproduced here.

## Boundaries and remaining work

- Actual installed Steam engine queried using --version: **4.8.stable.steam.6b1d9928d**. Package requires 4.7.2. No old package was launched/imported under 4.8. Pinned engine preparation remains with 00.
- New interactive menu flow, actual ten-level entry/progression, pause/resume/reset, Save/Cold Continue, softlocks and shortcuts: NOT_RUN / NOT_ASSESSED. Static availability and historical snapshots cannot close these items.
- No eligible human participant: Human QA and first-time comprehension NOT_RUN. No simulated player quotations, timing or predictions.
- Art approval unchanged; no frozen resources modified. Scrolling naturally crops off-screen settings/catalog items; this alone was not filed as a clipping bug. Existing readable primary menu actions were not reported as blocked.

## Reuse / integration

Run from any worktree with the source object available:

```powershell
python tests/beta_sprint/mv30_qa08/audit_package.py --build E:/godot/beta-sprint-builds/beta_native_character_menu_20261029_02 --repo E:/godot/worktrees/mv30-qa08 --historical-evidence E:/godot/qa/native_package02_graphical_20261029_01 --out <new-absolute-output-file>
```

Output must not already exist. Exit 0 covers only read-only package/catalog/capture checks. No production connection is required. 00 may cherry-pick these scoped QA files; 07 owns visual fixes and should bind retests to the new package SHA. Normal Owner-branch push and remote SHA verification are reported separately in the final handoff. No main merge or tag operations.
