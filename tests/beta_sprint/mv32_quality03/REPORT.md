# MV32 Quality 03 — editor loading an exported PCK

PASS for the specific Owner 12 run4 trial below. Tool baseline
c0a704ace9063df21463991f6b7f34b74683b890. Package source
31edc69803ef04e0a1e4911eda58b11f94c00466 predates the newer Chinese goal signs.
No certification of those changes, release EXE, audio quality or Human QA.

Windows Python with Pillow, pinned official Godot 4.7.2 ed1daf0bf. For another
trusted export substitute its export root and a never-used output path.
Use the Owner 12 files.json, entries.json and origin.json from that export.

    $r = 'E:/godot/qa/mv31-pack12-1798572613893/run4'
    $o = 'E:/godot/qa/mv32-quality03-NEW'
    $hash = (Get-Content "$r/files.json" -Raw | ConvertFrom-Json).'Mutsumi.pck'
    python -B tests/beta_sprint/mv32_quality03/packed.py --pck "$r/trial/Mutsumi.pck" --sha256 $hash --out $o
    if ($LASTEXITCODE) { throw 'Campaign failed' }
    python -B tests/beta_sprint/mv32_quality03/verify.py $o $r

Evidence E:/godot/qa/mv32-quality03-01. The copied PCK SHA-256 matched
b49085a8986feb3216c038a1fb3935963b4fcbea3a8cce12b0288aa030df56ac.
Export inventory lists 177 compiled scripts and no plain .gd. Checked
remaps for Shell, spatial factory and Goal. Only four test scripts and route
JSON accompany the PCK. The external scripts redirect test dependencies and
QA folder prefix only. Production res:// paths resolve from the mounted pack.
No source project import. This exercises dependencies reached by these routes,
not every bytecode entry or unused asset.

| Private desktop process | PID | Checks | Goals | Completed/unlocked | PNG |
|---|---:|---:|---:|---:|---:|
| fresh | 25484 | 150 | 6 | 6/7 | 13 |
| continue | 11816 | 95 | 5 | 10/10 | 11 |
| cold | 19860 | 37 | 1 | 10/10 | 3 |

282 assertions, zero failures. D3D12 Forward+ 1280×900, Dummy audio.
All exits zero, no Godot log warnings/errors, no mount drift. PID from
Godot, separate stderr unavailable. Reused mv31 internal menu and legacy
input events and real spatial Runtime actions, no external input or seeded
progress. Primary and backup hashes matched across restarts. S01 and S05
replays preserved unique completions. Offline controls passed independently.
See identity.json and each stage's process.json, report.json, run.log and PNGs.
00 should rerun both commands on the final export and test native launch separately.
