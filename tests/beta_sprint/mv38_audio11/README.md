# MV38 exported audio regression

Run tools/mv31_export12/export.py with a fresh --output outside the repo,
the pinned 4.7.2 cache and TPZ, and the full --commit. Then run from repo root
with a new label per invocation (outputs go to E:/godot/qa/mv38-audio11-LABEL).

    python tests/beta_sprint/mv38_audio11/run.py EXPORT_ROOT LABEL raw
    python tests/beta_sprint/mv38_audio11/run.py EXPORT_ROOT LABEL2 menu
    python tests/beta_sprint/mv38_audio11/run.py EXPORT_ROOT LABEL3 play

The release EXE is cold-started by the exporter. The external probe runs
the official editor headless with Dummy and the unchanged trial PCK, or
the staged source project in raw mode. It uses in-engine events only.
Check the Python exit status. Any stderr, including cleanup warnings after
the GDScript PASS marker, fails the run. Bus peaks are digital measurements,
not a listening test. The probe checks all resources and loops, and exercises
the actual L01 route, which triggers a subset of the available effects.

## Recorded runs under E:/godot/qa/mv38-audio11-*

- red01 against mv37-00-export01 at 4d0eaf6. Zero streams assigned,
  18 imported resources readable. Menu position stayed at zero.
- export01 from 84cd9f15b45993660b5a1d8165f6e274dc695e7f.
  PCK SHA256 6b3cd82a97f5abd9bc2beba0d684e4fc39b05a69afe3734b810daa7dd9c00d99.
  Exporter passed. Its forced 90-frame cold exit reported two ObjectDB
  instances. Several forced 15-frame scene exits also warned.
- First concurrent menu01 run via request_quit reported one WAV and one
  playback at shutdown. Timing sensitivity remains possible. No suppression
  or change to Shell shutdown. Serial menu02 through menu05 were clean.
- Final serial runs final01 (raw), final02/04 (menu), final03/05 (play)
  passed with empty stderr. All 18 streams at 44100 Hz matched frame counts.
  Menu and exploration Ambience peaks near -39 dB, Goal SFX near -27 to
  -30 dB. Each play run recorded 13 rolls, 13 contacts, two shifts, one
  connect/disconnect pair, one goal and one completion cue.
