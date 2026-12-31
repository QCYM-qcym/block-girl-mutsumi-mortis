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
out = Path("E:/godot/qa") / ("mv84-audio11-" + sys.argv[1])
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
if mode not in ("baseline","candidate"):
    sys.exit("expected baseline or candidate")
os.environ["MV84_MODE"]=mode
script="tests/beta_sprint/mv84_audio11/probe.gd"
files.append("tests/beta_sprint/mv67_audio11/boundary.gd")
for name in files + ["tests/beta_sprint/mv46_audio11/check.gd",script]:
    target = project / name
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(root / name,target)
if mode == "candidate":
    def replace_once(path, old, new):
        path = project / "game/shell" / path
        src = path.read_text(encoding="utf8")
        assert src.count(old) == 1
        path.write_text(src.replace(old, new), encoding="utf8", newline="\n")

    view = "visual_02/menu_view.gd"
    replace_once(view, "signal presentation_world_selected", "signal preview_accepted\nsignal presentation_world_selected")
    replace_once(view, "\t\t\tset_world_layer(item[1])", """			var changed := _world_layer != int(item[1])
			set_world_layer(item[1])""")
    replace_once(view, "presentation_world_selected.emit(item[1]))", """presentation_world_selected.emit(item[1])
			if changed: preview_accepted.emit())""")
    replace_once(view, "func(): backdrop.request_motion(item[1]))", """func():
			if backdrop.request_motion(item[1]): preview_accepted.emit())""")
    backdrop = "visual_02/character_backdrop.gd"
    replace_once(backdrop, "request_motion(kind: String) -> void:\n if _reduced or not _can_render(): return",
                 "request_motion(kind: String) -> bool:\n if _reduced or not _can_render(): return false")
    replace_once(backdrop, "  return\n # A second tap", "  return false\n # A second tap")
    replace_once(backdrop, "\n\nfunc _reset_motion", "\n return true\n\nfunc _reset_motion")
    wire = "shell.view.presentation_world_selected.connect(_select_presentation_world)"
    replace_once("game_feel_host.gd", wire, wire+'\n\tshell.view.preview_accepted.connect(_ui_cue.bind("select"))')
director = "game/feel/audio/audio_director.gd"
(out / "director.sha256").write_text(hashlib.sha256((project / director).read_bytes()).hexdigest())
cmd = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(project)]
if isolated(cmd + ["--editor", "--import", "--log-file", str(out / "import.log")], project, 240):
    sys.exit("Import failed")
cmd.remove("--headless")
args = cmd + ["--rendering-method","forward_plus","--windowed","--resolution","1280x720"] + ["--max-fps", "60", "--verbose", "--log-file", str(out / "run.log"), "--script", "res://" + script]
code = isolated(args, project, 480)
log = (out / "run.log").read_text(encoding="utf8", errors="replace")
issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:|Leaked instance:).*$", log, re.M)
report = json.loads((out / "audit.json").read_text(encoding="utf8")) if (out / "audit.json").exists() else {}
summary = dict(mode=mode,head=subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip(),
               code=code, diagnostics=issues, checks=report.get("checks"), failures=report.get("failures"),
               findings=report.get("issues"), finished=report.get("finished"), goals=len(report.get("goals", [])))
(out / "process.json").write_text(json.dumps(summary, indent=2))
print(summary)
graphics_warning = "WARNING: Image format RGB8 not supported by hardware, converting to RGBA8."
if code or any(msg.strip()!=graphics_warning for msg in issues) or not summary["finished"] or summary["failures"] or summary["findings"]:
    sys.exit(1)
