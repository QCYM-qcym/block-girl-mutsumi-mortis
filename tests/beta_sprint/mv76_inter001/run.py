"""Use the preview bytes in a disposable, noninteractive Windows desktop."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys

here = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0,str(here.parent / "mv30_space009"))
from run_isolated import isolated

native = Path("E:/godot/qa/mv75-pack12-01/native")
out = Path(sys.argv[1]).resolve()
if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv76-inter001-"):
    raise ValueError(out)
out.mkdir()
trial = out/"copy"
origin = json.loads((native/"origin.json").read_bytes())
files = json.loads((native/"files.json").read_bytes())
assert origin["commit"] == "b0ed877b03f0a1ba531dd0eee77574791272eff0"
def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

shutil.copytree(native/"trial",trial)
for key in ("TEMP","TMP","APPDATA","LOCALAPPDATA"):
    path = out/"profile"/key
    path.mkdir(parents=True)
    os.environ[key] = str(path)
os.environ["MV37_OUT"] = out.as_posix()
# Append only the input/focus helpers from mv37 to the external SceneTree script.
controls = (here.parent/"mv37_ui07/controls.gd").read_text("utf8")
probe = out/"probe.gd"
probe.write_text("extends SceneTree\n"+controls[controls.index("const SAVE"):controls.index("func run()")]+
                 controls[controls.index("func frames("):controls.index("func menu()")]+
                 (here/"body.txt").read_text("utf8"),"utf8")
engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
assert digest(engine)==origin["engine"]["engine/"+engine.name]
assert all(digest(trial/p)==h for p,h in files.items())
smoke = [str(trial/"Mutsumi.exe"),"--windowed","--resolution","960x720","--audio-driver","Dummy",
         "--quit-after","80","--","--shell-save=user://mv76-smoke.json"]
smoke_code = isolated(smoke,trial,45)
exe = engine
args = [str(exe),"--main-pack",str(trial/"Mutsumi.pck"),"--windowed","--resolution","960x720",
        "--audio-driver","Dummy","--log-file",str(out/"run.log"),"--quit-after","1400",
        "--script",str(probe),"--","--shell-save=user://mv76-menu.json"]
code = isolated(args,trial,65)
assert all(digest(native/"trial"/p)==digest(trial/p)==h for p,h in files.items())
(out/"receipt.json").write_text(json.dumps(dict(smoke=smoke,smoke_code=smoke_code,code=code,args=args,files=files,origin=origin),indent=2))
log = (out/"run.log").read_text("utf8",errors="replace")
report = json.loads((out/"report.json").read_bytes())
print(smoke_code,code,report["checks"],report["failures"],report["events"])
assert all(digest(out/s["name"])==s["sha256"] for s in report["shots"])
assert smoke_code==code==0 and "ERROR:" not in log and not report["failures"]
