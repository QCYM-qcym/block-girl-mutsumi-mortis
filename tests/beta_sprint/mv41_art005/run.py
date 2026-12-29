import hashlib, os, shutil, sys
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tests/beta_sprint/mv30_space009"))
from run_isolated import isolated

engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
assert hashlib.sha256(engine.read_bytes()).hexdigest() == "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
out = Path(sys.argv[1]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv41-art005-")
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
cmd = [str(engine),"--path",str(project),"--audio-driver","Dummy"]
if isolated(cmd + ["--headless","--import","--log-file",str(out/"import.log")],project,180):
    raise RuntimeError("Import failed")

import json, subprocess
base = subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip()
for folder in ["tests/beta_sprint/ui_motion_native","tests/beta_sprint/spatial_formal","tests/playtest"]:
    shutil.copytree(root/folder,project/folder)
shutil.copyfile(Path(__file__).with_name("probe.gd"),project/"probe.gd")
for size in (sys.argv[2:] or ["960x720","1280x900"]):
    assert size in ("960x720","1280x900")
    dest=out/size
    dest.mkdir()
    os.environ["MV41_CAPTURE"]=dest.as_posix()
    log=dest/"run.log"
    result=isolated(cmd+["--resolution",size,"--script","res://probe.gd","--log-file",str(log)],project,300)
    data=log.read_text(encoding="utf8")
    print(size,result,data[-450:],flush=True)
    (dest/"receipt.json").write_text(json.dumps(dict(base=base,module=hashlib.sha256((project/"game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd").read_bytes()).hexdigest(),exit=result,probe=hashlib.sha256((project/"probe.gd").read_bytes()).hexdigest())))
    if result or "ERROR:" in data or not (dest/"report.json").exists():
        raise RuntimeError(log)
