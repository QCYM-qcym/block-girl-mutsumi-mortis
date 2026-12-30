# Staging and desktop isolation adapted from mv60_audio11/run.py.
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True
here = Path(__file__).resolve().parent
root = here.parents[2]
sys.path.insert(0, str(here.parent / "mv30_space009"))
from run_isolated import isolated

engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
if hashlib.sha256(engine.read_bytes()).hexdigest() != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
    sys.exit("Expected official 4.7.2")
if not sys.argv[1].isalnum():
    sys.exit("Provide a fresh alphanumeric label")
out = Path("E:/godot/qa") / ("mv75-audio11-" + sys.argv[1])
out.mkdir()
for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
    (out / key).mkdir()
    os.environ[key] = str(out / key)
project = out / "project"
files = subprocess.check_output(["git", "ls-files", "-z", "--", "foundation", "game", "prototype",
    "production", "experiments", "tools", "project.godot", "default_bus_layout.tres", "icon.svg",
    "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd", "tests/beta_sprint/mv34_audio11/audit.gd",
    "tests/beta_sprint/mv30_quality03/progression.gd", "tests/beta_sprint/spatial_formal/shell_lifecycle.gd",
    "tests/beta_sprint/shell_batch_02/delivered_routes.json", "tests/foundation/level/baker_fixture.gd"],
    cwd=root).decode().strip("\0").split("\0")
files.append("tests/beta_sprint/mv62_audio11/meter.gd")
mode = sys.argv[2]
if mode not in ("duck","lab","replay"):
    sys.exit("expected duck, lab or replay")
script = "tests/beta_sprint/mv75_audio11/" + ("lab.gd" if mode=="lab" else "probe.gd")
if mode=="lab":
    files.append("tests/beta_sprint/mv62_audio11/control.gd")
if mode=="replay":
    os.environ["MV70_ORDER"]="forward"
    files.append("tests/beta_sprint/mv67_audio11/boundary.gd")
for name in files + ["tests/beta_sprint/mv46_audio11/check.gd", script]:
    target = project / name
    target.parent.mkdir(parents=True, exist_ok=True)
    if name==script and mode in ("duck","replay"):
        # Reuse MV73/MV70 unmodified apart from the isolated save and evidence prefix.
        source = here.parent / ("mv73_audio11/probe.gd" if mode=="duck" else "mv70_audio11/replay.gd")
        target.write_text(source.read_text().replace("mv73","mv75").replace("mv70","mv75"),newline="\n")
    else:
        shutil.copyfile(root / name, target)
director = "game/feel/audio/audio_director.gd"
(out / "director.sha256").write_text(hashlib.sha256((project / director).read_bytes()).hexdigest())
cmd = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(project)]
if isolated(cmd + ["--editor", "--import", "--log-file", str(out / "import.log")], project, 240):
    sys.exit("Import failed")
args = cmd + ["--max-fps", "60", "--verbose", "--log-file", str(out / "run.log"), "--script", "res://" + script]
code = isolated(args, project, 480)
log = (out / "run.log").read_text(encoding="utf8", errors="replace")
issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:|Leaked instance:).*$", log, re.M)
report = json.loads((out / "audit.json").read_text(encoding="utf8")) if (out / "audit.json").exists() else {}
summary = dict(mode=mode,head=subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip(),
               code=code, diagnostics=issues, checks=report.get("checks"), failures=report.get("failures"),
               findings=report.get("issues"), finished=report.get("finished"), goals=len(report.get("goals", [])))
(out / "process.json").write_text(json.dumps(summary, indent=2))
print(summary)
if mode=="lab":
    sys.exit(int(bool(code or issues or "LAB_PASS" not in log)))
if code or issues or not summary["finished"] or summary["goals"] != 10 or summary["failures"] or summary["findings"]:
    sys.exit(1)
