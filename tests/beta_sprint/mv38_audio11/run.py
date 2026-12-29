import os
from pathlib import Path
import subprocess
import sys

trial = Path(sys.argv[1]).resolve()
out = Path("E:/godot/qa") / ("mv38-audio11-" + sys.argv[2])
if out.parent != Path("E:/godot/qa"):
    raise ValueError(out)
out.mkdir()
mode = sys.argv[3]
env = os.environ.copy()
for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
    (out / key).mkdir()
    env[key] = str(out / key)
target = ["--path", trial / "project"] if mode == "raw" else ["--main-pack", trial / "trial/Mutsumi.pck"]
cmd = [trial / "Godot_v4.7.2-stable_win64.exe", "--headless", "--audio-driver", "Dummy",
       "--verbose", *target, "--quit-after", "4000", "--script", Path(__file__).resolve().with_name("probe.gd"), "--", mode]
with (out / "stdout").open("wb") as stdout, (out / "stderr").open("wb") as stderr:
    result = subprocess.run(cmd, cwd=out, env=env, stdout=stdout, stderr=stderr,
                            creationflags=subprocess.CREATE_NO_WINDOW, timeout=50)
log = (out / "stdout").read_text(encoding="utf8")
errors = (out / "stderr").read_text(encoding="utf8")
print(out, result.returncode, errors[:800])
print("\n".join(line for line in log.splitlines() if line.startswith("MV38")))
if result.returncode or errors.strip() or "MV38 PASS" not in log or "Leaked instance" in log:
    sys.exit(1)
