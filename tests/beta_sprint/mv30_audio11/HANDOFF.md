# MV30 Audio11 — menu exit leak diagnosis

Owner11; branch `feat/mv30-audio11`; worktree `E:/godot/worktrees/mv30-audio11`; base `d2dcf255601622e56879d48a1db09d824a831f1b`.

**Diagnosis complete; timed-exit warning reproduced, NOT fixed. No production changes.** This task explicitly requested evidence only if the problem belongs to the engine/another boundary. Both 4.7.2 and Steam4.8 reproduce the same two leaked native objects with a plain AudioStreamPlayer, without AudioDirector: AudioStreamWAV + AudioStreamPlaybackWAV. The trigger is engine termination while a valid loop is playing. This isolates the observed behavior to the native playback/abrupt-exit boundary; it does not establish a particular engine source-code defect.

| Exit case | Godot4.7.2 leaked objects | Godot4.8 leaked objects |
|---|---:|---:|
| Actual unchanged main menu, --quit-after180 | 2 | 2 |
| Actual unchanged Shell.request_quit() | 0 | 0 |
| AudioDirector playing menu, SceneTree.quit() | 2 | 2 |
| Plain AudioStreamPlayer with valid loop endpoints, SceneTree.quit() | 2 | 2 |
| AudioDirector.clear(), wait0.2s, quit | 0 | 0 |
| Plain player.stop(), wait0.2s, quit | 0 | 0 |
| Empty scene, quit | 0 | 0 |

14 diagnostic exit cases, all exit0; two isolated import runs exit0. Normal menu quit stderr0 in both engines. Warning-bearing cases are **reproductions of the issue**, not leak-free PASS. All final raw logs remain under new `E:/godot/qa/mv30-audio11-*` directories; RESULTS.json binds paths, engine hashes, process records and stdout/stderr hashes. Minimal projects retain all executed source bytes/hashes; application snapshots retain the actual unchanged game/Foundation/production files and import cache. No import occurred in any Owner/00 worktree.

## Investigation details and limits

The initial plain-player control omitted the loop_end endpoint and had stopped before exit; its clean result was invalid as a looping-playback control. That is corrected in the retained final probe, which prints PLAYING=true at abrupt exit. Preliminary stream-detach and exit-callback-only cleanup changes did not eliminate the warning; both were fully reverted. One intermediate repeated Director abrupt exit produced zero objects rather than the expected two; the raw failed expectation remains at `mv30-audio11-final48-director`. The race is intermittent; final probes explicitly accept0/2 for abrupt termination only, while stop/wait/empty must be0. They are diagnostic tools, not tests claiming a fix. No warning output is filtered or disabled.

Early evidence directories preserve older executed script variants in their project snapshots. Only final47-*, final48b-*, application47-01 and application48-02 are counted in RESULTS.json. The earlier application48-01 import had an SVG target-canvas warning; that raw warning is preserved separately. Final application import runs have no script errors. No graphical/hardware-audio listening or Human QA was performed: all engine executions were headless with isolated APPDATA/LOCALAPPDATA/XDG_DATA_HOME profiles and no external input. Dummy audio results must not be described as WASAPI or subjective audio approval.

## Integration handoff to00

No AudioDirector wiring change is necessary for the observed normal menu quit: its existing Shell.request_quit path is clean on both tested engines. Do not suppress ObjectDB warnings or add arbitrary teardown waits inside AudioDirector._exit_tree; cleanup during that callback did not solve the immediate-quit case. A timed process exit bypasses the application's orderly shutdown. If a clean automated shutdown is required, a harness should exercise the actual Shell.request_quit path (menu_quit.gd), and retain an independent abrupt-exit probe as a known limitation. That harness/lifecycle decision belongs to00; this Owner did not change Shell, Runtime, SaveStore, music, project settings or engine versions.

Reproduction from this worktree:

```powershell
python -X utf8 tests/beta_sprint/mv30_audio11/run_probe.py E:/godot/qa/mv30-audio11-NEW-PROBE E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe plain
python -X utf8 tests/beta_sprint/mv30_audio11/run_application.py E:/godot/qa/mv30-audio11-NEW-APPLICATION E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe
```

Use fresh directory names. Application runner makes an isolated source copy/import and executes both timed and normal exits. Commit/push and remote SHA are reported in the final delivery; raw external profiles/caches/assets are not staged for publication. Integration: PENDING_00; Human QA: NOT_RUN.
