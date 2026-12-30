"""Run the corrected mv67 checks in a private copy of the mv73 frame run."""
from pathlib import Path
import os
import shutil
import sys
import json

here = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(here.parent / name) for name in ("mv30_quality03", "mv30_space009")]
from runner import ENGINE, ROOT, sha
from run_isolated import isolated

base = Path(sys.argv[1]).resolve()
if base.parent != Path("E:/godot/qa") or not base.name.startswith("mv73-inter001-"):
    raise ValueError(base)
if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
    raise ValueError("Expected official Godot 4.7.2")
out = base.with_name(base.name+"-rapid")
out.mkdir()
project = out/"project"
shutil.copytree(base.with_name(base.name+"-frames")/"project",project)
actor = "game/shell/visual_02/character_backdrop.gd"
assert sha(project/actor) == sha(ROOT/actor)
for name in ("pointer","motion"):
    dest = out/name
    dest.mkdir()
    for key in ["TEMP","TMP","LOCALAPPDATA","APPDATA"]:
        folder = (dest if name=="pointer" else dest/"profile")/key
        folder.mkdir(parents=True)
        os.environ[key] = str(folder)
    os.environ.update(MV37_OUT=dest.as_posix(),MV67_INTER001=dest.as_posix())
    path = f"tests/beta_sprint/mv67_inter001/{name}.gd"
    (project/path).parent.mkdir(exist_ok=True)
    source = (ROOT/path).read_text("utf8").replace("mv67-inter001-","mv73-inter001-")
    (project/path).write_text(source,"utf8")
    log = dest/"run.log"
    cmd = [str(ENGINE),"--path",str(project),"--audio-driver","Dummy","--fixed-fps","60",
           "--disable-vsync","--quit-after","5000","--log-file",str(log),"--script","res://"+path,
           "--","--shell-save=user://"+name+".json"]
    code = isolated(cmd,project,180)
    report = json.loads((dest/("pointer.json" if name=="pointer" else "report.json")).read_bytes())
    print(name,code,report["checks"],report["failures"],flush=True)
    assert not code and not report["failures"] and "ERROR:" not in log.read_text("utf8")
