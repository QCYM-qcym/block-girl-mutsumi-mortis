"""Adapted from mv84, mv83, mv82 and mv60_fall10a/run.py. Render actual spatial chapter frames on Owner009's private Win32 desktop."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True
here = Path(__file__).resolve().parent
repo = here.parents[2]
sys.path.insert(0, str(here.parent / "mv30_space009"))
from run_isolated import isolated

out = Path(sys.argv[1]).resolve()
if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv85-fall10a-"):
    raise ValueError("Expected fresh Owner10A QA path")
out.mkdir(exist_ok=False)
for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
    folder = out / "profile" / key
    folder.mkdir(parents=True)
    os.environ[key] = str(folder)
os.environ["MV84_QA"] = out.as_posix()
engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

if digest(engine) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
    raise RuntimeError("Expected official Godot 4.7.2")
project = out / "project"
for name in ["game", "foundation", "experiments", "production", "prototype", "tools"]:
    shutil.copytree(repo / name, project / name)
for name in ["project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import"]:
    if (repo / name).exists():
        shutil.copyfile(repo / name, project / name)
script = "tests/beta_sprint/mv85_fall10a/probe.gd"
(project / script).parent.mkdir(parents=True)
shutil.copyfile(repo / script, project / script)
parent = "tests/beta_sprint/mv84_fall10a/probe.gd"
(project / parent).parent.mkdir(parents=True)
shutil.copyfile(repo / parent, project / parent)
source = "game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd"
cmd = [str(engine), "--path", str(project), "--audio-driver", "Dummy"]
if isolated(cmd + ["--headless", "--editor", "--import", "--log-file", str(out / "import.log")], project, 200):
    raise RuntimeError("Import failed")
code = isolated(cmd + ["--fixed-fps", "60", "--resolution", sys.argv[2], "--rendering-method", "gl_compatibility",
                       "--log-file", str(out / "run.log"), "--script", "res://" + script], project, 380)
record = dict(resolution=sys.argv[2], renderer="gl_compatibility", probe_sha256=digest(project / script), exit_code=code, sha256=digest(project / source), engine=digest(engine),
              head=subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=repo, text=True).strip(),
              external_input=False, desktop="private", unchanged=digest(project / source)==digest(repo / source))
(out / "launch.json").write_text(json.dumps(record, indent=2))
print((out / "run.log").read_text(encoding="utf8", errors="replace")[-1600:])
if code or not record["unchanged"] or not (out / "report.json").exists():
    raise RuntimeError("Review run.log and report.json")
