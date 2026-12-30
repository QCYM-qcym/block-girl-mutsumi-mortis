import hashlib, os, shutil, sys
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tests/beta_sprint/mv30_space009"))
from run_isolated import isolated

engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
assert hashlib.sha256(engine.read_bytes()).hexdigest() == "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
out = Path(sys.argv[1]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv64-art005-")
out.mkdir(exist_ok=False)
project = out / "project"
for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
    folder = out / "profile" / key
    folder.mkdir(parents=True)
    os.environ[key] = str(folder)
for folder in ("game","foundation","prototype","experiments","production","tools"):
    shutil.copytree(root / folder, project / folder)
for name in ("project.godot","default_bus_layout.tres","icon.svg","icon.svg.import"):
    shutil.copyfile(root / name, project / name)
import json,subprocess
for name in ['tests/beta_sprint/mv33_rt01','tests/beta_sprint/mv64_art005']:
    shutil.copytree(root/name,project/name)
if isolated([str(engine),'--headless','--path',str(project),'--import','--log-file',str(out/'import.log')],project,180):
    raise RuntimeError('import failed')
engine=str(engine)
module=project/"game/levels/mutsumi/batch_01/levels_3d/endpoint_pair.gd"
os.environ["MV33_RT01"]=out.as_posix()
script="mv64_art005/probe.gd"
args=[engine,"--fixed-fps","60","--path",str(project),"--resolution","1280x900","--audio-driver","Dummy","--log-file",str(out/"run.log"),"--script","res://tests/beta_sprint/"+script]
code=isolated(args,project,240)
(out/"receipt.json").write_text(json.dumps(dict(args=args,exit=code,sha256=hashlib.sha256(module.read_bytes()).hexdigest()),indent=2))
sys.exit(code)
