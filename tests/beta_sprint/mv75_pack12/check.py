"""Run only against a trusted mv31 rehearsal on Windows."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / "mv38_space009"))
from run_isolated import isolated

native, output = (Path(p).resolve() for p in sys.argv[1:3])
driver = sys.argv[3]
method = {"d3d12": "forward_plus", "opengl3": "gl_compatibility"}[driver]
origin = json.loads((native / "origin.json").read_text())
engine = native / "Godot_v4.7.2-stable_win64.exe"
pack = native / "trial/Mutsumi.pck"
files = json.loads((native / "files.json").read_text())
for path, expected in [(engine, origin["engine"]["engine/" + engine.name]), (pack, files[pack.name])]:
    if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
        raise SystemExit(f"Hash mismatch {path}")

def git(*args):
    return subprocess.check_output(["git", *args], cwd=here.parents[2], text=True).splitlines()

sha = origin["commit"]
if git("rev-parse", "--verify", sha + "^{commit}") != [sha]:
    raise SystemExit("Unknown source")
added = git("diff", "--name-only", "--diff-filter=A",
            "c8325a011e3cc9f2cd24b0faed14ab45b5c75bda", sha, "--", "game")
scripts = [name for name in added if name.endswith(".gd")]
shaders = git("ls-tree", "-r", "--name-only", sha, "--", "game", "production", "foundation", "experiments")
shaders = [name for name in shaders if name.endswith(".gdshader")]
entries = set(json.loads((native / "entries.json").read_text()))
expected = set(shaders) | {s + suffix for s in scripts for suffix in ("c", ".remap")}
if not shaders or "game/shell/visual_02/menu_iris.gd" not in scripts or expected - entries:
    raise SystemExit(f"Missing resources {expected - entries}")
output.mkdir(parents=True, exist_ok=False)
profile = output / "profile"
profile.mkdir()
for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
    os.environ[key] = str(profile)
os.environ["MV75_EVIDENCE"] = output.as_posix()
(output / "resources.txt").write_text("".join("res://" + s + "\n" for s in scripts + shaders),
                                      encoding="utf8", newline="\n")
log = output / "packed.log"
code = isolated([str(engine), "--main-pack", str(pack), "--script", str(here / "packed.gd"),
                 "--rendering-method", method, "--rendering-driver", driver, "--audio-driver",
                 "Dummy", "--windowed", "--resolution", "1280x720", "--log-file", str(log)],
                output, 100)
report = log.read_text(encoding="utf8")
print(report[-1500:])
device = {"d3d12": "D3D12 ", "opengl3": "OpenGL API "}[driver]
if (code or device not in report or "MV75_JOIN_PASS" not in report
        or any(s in report for s in ("ERROR:", "ObjectDB", "Thread started"))):
    raise SystemExit(f"Probe failed, exit {code}")
print("PASS", sha, len(scripts), "scripts", len(shaders), "shaders")
