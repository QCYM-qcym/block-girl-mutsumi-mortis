# MV37 audio exit audit

Run python tests/beta_sprint/mv37_audio11/run.py FreshName from this checkout. Requires E:/godot/qa/mv37-00-export01. The driver copies and hashes the exported EXE, PCK and Godot 4.7.2 editor, then uses headless Dummy with fresh per-process profiles. No OS input or full playthrough. This is a diagnostic recorder. Its exit status measures execution, not warning-free playback.

## Open export defect

Both real Shell probes on the exported PCK entered MAIN_MENU with playing=[] and 18 missing audio resource diagnostics. L01 via New Game also reported an idle Shell director. The menu WAV path failed FileAccess.file_exists and passed ResourceLoader.exists. All 18 reported paths loaded as nonempty AudioStreamWAV resources via ResourceLoader after the snapshot. The controls never assigned these to the players. See menu.stdout and shell_l01.stdout.

Recommend 00 coordinate an AudioDirector change around game/feel/audio/audio_director.gd lines 56–69. Support imported WAVs via ResourceLoader when raw PCM is unavailable, duplicate before changing loop metadata, and validate loop frames against imported length/rate. Recheck menu, exploration, actual cue playback and normal shutdown in a new export. No production patch here.

## Shutdown observations

The original cold log and copied EXE cold90 had empty stderr. The real Shell scene loaded through editor --main-pack returned from request_quit at menu and in L01 with zero leaks. This does not establish shutdown with working Shell BGM. No hardware listening was attempted.

All five original scene logs and all five direct --quit-after 15 repetitions show two WAVs plus two WAV playbacks. In five additional immediate-quit controls every leaked ID matches the active pair of P01 ambience players and their streams exactly, after converting signed GDScript IDs to unsigned 64-bit. In five unload controls queue_free followed by observation of four weak references allowed all four to expire in 47–101 ms. No exit warnings remained. This supports a teardown timing explanation. Keep abrupt startup diagnostics separate from graceful lifecycle checks. Avoid a fixed delay or suppressed stderr.

Results index covers six original logs (rows without pid) and 18 new processes from mv37-audio11-03. Original 01 probe stopped on unexpected missing menu music. 02 reproduced the findings before signed ID normalization and the imported resource check. Raw logs remain external. No game files, previous evidence or saves were modified.
