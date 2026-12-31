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
out = Path("E:/godot/qa") / ("mv78-audio11-" + sys.argv[1])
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
os.environ["MV78_MODE"]=mode
script="tests/beta_sprint/mv78_audio11/probe.gd"
files.append("tests/beta_sprint/mv67_audio11/boundary.gd")
for name in files + ["tests/beta_sprint/mv46_audio11/check.gd",script]:
    target = project / name
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(root / name,target)
host = project / "game/shell/game_feel_host.gd"
text = host.read_text(encoding="utf8")
if mode=="candidate":
    # Modify only the freshly staged file. A direct lab load is not a click.
    wire = 'lab_entry.pressed.connect(launch_lab.bind("a"))'
    end = '\t_restore_settings_focus.call_deferred()\n\nfunc _route_options'
    assert text.count(wire)==text.count(end)==1
    text = text.replace(wire, """lab_entry.pressed.connect(func():
		if shell.settings_open or shell.state != Shell.State.MAIN_MENU: return
		launch_lab("a")
		_ui_cue("select"))""")
    text = text.replace(end, """	if not shell._closing_settings_for_quit and shell.state in [Shell.State.MAIN_MENU, Shell.State.LEVEL_SELECT]:
		_ui_cue("back")
""" + end)
    host.write_text(text,encoding="utf8",newline="\n")
    shell = project / "game/shell/game_feel_shell.gd"
    src = shell.read_text(encoding="utf8")
    # The existing quit path cancels settings before setting _quit_requested.
    old = "if settings_open: cancel_settings()"
    assert src.count(old)==1
    src = src.replace("var _quit_requested", "var _closing_settings_for_quit := false\nvar _quit_requested")
    src = src.replace(old, """if settings_open:
		_closing_settings_for_quit=true
		cancel_settings()
		_closing_settings_for_quit=false""")
    shell.write_text(src,encoding="utf8",newline="\n")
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
if code or issues or not summary["finished"] or summary["failures"] or summary["findings"]:
    sys.exit(1)
