"""Run after run.py, on a fresh copy of its imported project."""
from pathlib import Path
import os, sys, shutil, json
from run import ENGINE, PIN, ROOT, isolated, digest

out = Path(sys.argv[2]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv67-inter001-")
assert digest(ENGINE) == PIN
out.mkdir()
project = out / "project"
shutil.copytree(Path(sys.argv[1])/"project", project)
for key in ["TEMP","TMP","LOCALAPPDATA","APPDATA"]:
    (out/key).mkdir()
    os.environ[key] = str(out/key)
os.environ["MV37_OUT"] = out.as_posix()
for path in ["tests/beta_sprint/mv67_inter001/pointer.gd","tests/beta_sprint/mv37_ui07/controls.gd",
             "tests/playtest/test_batch_01_runtime.gd","tests/foundation/level/baker_fixture.gd",
             "tests/beta_sprint/ui_motion_native/test_backdrop.gd"]:
    (project/path).parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(ROOT/path,project/path)
for name, script in [("legacy","ui_motion_native/test_backdrop.gd"),("pointer","mv67_inter001/pointer.gd")]:
    log = out/(name+".log")
    args = [str(ENGINE),"--path",str(project),"--audio-driver","Dummy","--log-file",str(log)]
    args += ["--headless"] if name=="legacy" else ["--fixed-fps","60","--quit-after","1300"]
    code = isolated(args + ["--script","res://tests/beta_sprint/"+script,"--","--shell-save=user://taps.json"],project,80)
    data = log.read_text(encoding="utf8")
    print(name,code,data[-350:])
    assert not code and "ERROR:" not in data and "WARNING:" not in data
report = json.loads((out/"pointer.json").read_text(encoding="utf8"))
print(report["checks"], report["failures"])
assert not report["failures"]
