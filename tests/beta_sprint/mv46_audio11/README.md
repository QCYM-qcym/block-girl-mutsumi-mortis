# MV46 ten-level Shell audio audit

From the repository root on Windows, use a fresh alphanumeric label.

    python tests/beta_sprint/mv46_audio11/run.py 01
    python tests/beta_sprint/mv46_audio11/summarize.py E:/godot/qa/mv46-audio11-01

Run 01 at 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1 used official Godot 4.7.2
on a private Win32 desktop with headless Dummy. The runner copies project files,
imports and runs in the evidence folder with a fresh profile. It reuses mv30
desktop isolation and the mv34 audio audit's observers and natural campaign
routes. No OS input, injected progress, simulated Goal or production edits.

The 264 checks passed across ten actual completions. See results.json for
per-level measurements and counts. External audit.json contains player states,
timestamps, cue identities and real goals. run.log and process.json cover exit.
No warning, leak or error was found in the runtime log. No separate stderr capture.

- Spawn and result samples at +0.85 s check for lingering music. Each pause
  checks suspended voices and frozen position. Resume checks advancing playback.
- Both chapter openings apply Master/Music/SFX 65/35/55 percent, save mute
  and then unmute. The Master flag and bus gains are checked. Ambience peaks
  are upstream of Master mute and can remain nonzero during mute.
- During active routes the test watches for Ambience below -100 dB for
  0.5 s and Surface playback moving backwards outside normal loop wrap.
  No such gaps or restarts were observed. It checks world targets and counts
  shifts, goals and result cues. The summary groups identities by owner,
  level and cue. All three buses had zero effects at boot.
- Coverage is limited to these routes and sampling windows. Dummy cannot
  certify perceived reverb, clicks, device output or short transition artifacts.
  Human listening and export testing were outside this run.
