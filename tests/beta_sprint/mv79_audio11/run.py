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
out = Path("E:/godot/qa") / ("mv79-audio11-" + sys.argv[1])
out.mkdir()
for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
    (out / key).mkdir()
    os.environ[key] = str(out / key)
if sys.argv[2:] not in ([], ["candidate"]):
    sys.exit("Optional second argument is candidate")
os.environ["MV79_VARIANT"] = "candidate" if sys.argv[2:] else "standard"
project = out / "project"
files = subprocess.check_output(["git", "ls-files", "-z", "--", "foundation", "game", "prototype",
    "production", "experiments", "tools", "project.godot", "default_bus_layout.tres", "icon.svg",
    "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd", "tests/beta_sprint/mv34_audio11/audit.gd",
    "tests/beta_sprint/mv30_quality03/progression.gd", "tests/beta_sprint/spatial_formal/shell_lifecycle.gd",
    "tests/beta_sprint/shell_batch_02/delivered_routes.json", "tests/foundation/level/baker_fixture.gd"],
    cwd=root).decode().strip("\0").split("\0")
script = "tests/beta_sprint/mv62_audio11/meter.gd"
files.append(script)
files.append("tests/beta_sprint/mv67_audio11/boundary.gd")
script = "tests/beta_sprint/mv79_audio11/probe.gd"
for name in files + ["tests/beta_sprint/mv46_audio11/check.gd", script]:
    target = project / name
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(root / name, target)
if sys.argv[2:]:
    # Apply only in the new QA copy. Keep the existing replay path separate.
    def patch(name, changes):
        path = project/name
        source = path.read_text(encoding="utf8")
        for old,new in changes:
            assert source.count(old)==1, old
            source = source.replace(old,new)
        path.write_text(source,encoding="utf8",newline="\n")

    patch("game/shell/game_feel_shell.gd",[
        ("func start_level(id:", """var carrying_result := false
func start_next_level() -> void:
	carrying_result = state == State.LEVEL_COMPLETE
	super.start_next_level()
	carrying_result = false

func show_main_menu() -> void:
	carrying_result = state == State.LEVEL_COMPLETE and catalog.next_id(current_id) == ""
	super.show_main_menu()
	carrying_result = false

func start_level(id:"""),
        ("if _classic_replay: game_feel.audio.clear_for_classic_replay()",
         "if _classic_replay or carrying_result: game_feel.audio.clear_for_classic_replay()")])
    patch("game/shell/game_feel_host.gd",[
        ("if audio and not keep_menu_audio: audio.clear()", """if audio and not keep_menu_audio:
		if shell.carrying_result: audio.clear_for_classic_replay()
		else: audio.clear()"""),
        ("\t\taudio.clear()\n\tif is_instance_valid(_legacy_audio):",
         "\t\tif not shell.carrying_result: audio.clear()\n\tif is_instance_valid(_legacy_audio):"),
        ('else: audio.set_music("none")','elif not shell.carrying_result: audio.set_music("none")')])
    patch("game/feel/audio/audio_director.gd",[
        ('if context != "exploration" and _replay_remaining > 0.0:',
         'if context == "none" and _replay_remaining > 0.0:')])
director = "game/feel/audio/audio_director.gd"
(out / "director.sha256").write_text(hashlib.sha256((project / director).read_bytes()).hexdigest())
cmd = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(project)]
if isolated(cmd + ["--editor", "--import", "--log-file", str(out / "import.log")], project, 240):
    sys.exit("Import failed")
args = cmd + ["--max-fps", "60", "--verbose", "--log-file", str(out / "run.log"), "--script", "res://" + script]
code = isolated(args, project, 420)
log = (out / "run.log").read_text(encoding="utf8", errors="replace")
issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:|Leaked instance:).*$", log, re.M)
report = json.loads((out / "audit.json").read_text(encoding="utf8")) if (out / "audit.json").exists() else {}
summary = dict(head=subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip(),
               code=code, diagnostics=issues, checks=report.get("checks"), failures=report.get("failures"),
               findings=report.get("issues"), finished=report.get("finished"), goals=len(report.get("goals", [])))
(out / "process.json").write_text(json.dumps(summary, indent=2))
print(summary)
if code or issues or not summary["finished"] or summary["goals"] != 10 or summary["failures"] or summary["findings"]:
    sys.exit(1)
