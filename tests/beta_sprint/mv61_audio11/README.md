# MV61 paused exit regression

Both exports used tools/mv31_export12/export.py on a private desktop,
official 4.7.2, fresh profiles and evidence under E:/godot/qa/mv61-audio11-*.
base01/build used bd342142f4b0f2b2e5fc14a2412d8225f6e19158.
lock01/build used 2eeea9200bd979317cf19d547a4860f8d18b92d3.
Only AudioDirector changed between the exported snapshots.

The runner reuses mv60_pack12's probe, log parser and private-desktop launcher.
It records the pause and request frames and optionally varies level dwell time.
Use a fresh label per invocation. Run from this test directory with BUILD set
to the absolute output of the exporter, containing trial/Mutsumi.pck.

    python -B repeat.py BUILD LABEL 36 pause spatial_face_lock_lab sweep
    python -B repeat.py BUILD LABEL 12 pause spatial_face_lock_lab frame39
    python -B repeat.py BUILD LABEL 10
    python -B repeat.py BUILD LABEL 2 pause_resume
    python -B repeat.py BUILD LABEL 1 pause_cycles
    python -B repeat.py BUILD LABEL 3 pause mutsumi_l01
    python -B summary.py LABEL

Exit 1 flags stderr or leaks even after GRACEFUL_END. Exit 2 indicates
an incomplete probe. Separate per-process profiles use an in-memory unlock
to enter face_lock. The official editor mounts a copy of the exported PCK.
No OS input, device listening or interactive release EXE validation.

## Findings

Baseline initial01 was clean in 20 fixed-frame runs. In sweep01/case1,
pause and request both occurred at frame 39. The Shell returned normally
but stderr reported four leaked instances. All four IDs in stdout matched
the two exploration WAVs and playbacks. This was the only warning in the
36-process sweep across frames 38 through 73.

The change serializes the synchronous stop batch with the mixer only when
clearing a paused director still inside the tree. No new waiting period,
unpause, bus mutation, extra playback, quit override or warning filter.
The observations are consistent with a timing issue. The exact engine
interleaving was not measured.

The same sweep, twelve additional frame-39 runs and ten frame-44 runs
were clean. Two resume exits and three classic L01 same-frame exits were
clean. In four paused returns in cycles01 the four weak references expired
in 30–37 ms and menu music returned alone. See results.txt and each external
results.json. These samples do not rule out rarer timing issues. Forced
quit-after smoke tests bypass normal Shell shutdown and are outside this fix.
