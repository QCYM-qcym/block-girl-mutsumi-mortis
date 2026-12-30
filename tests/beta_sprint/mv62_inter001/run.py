# Adapted from mv47_art05 for the seal timing matrix.
import hashlib, os, shutil, sys
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tests/beta_sprint/mv30_space009"))
from run_isolated import isolated

engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
assert hashlib.sha256(engine.read_bytes()).hexdigest() == "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
out = Path(sys.argv[1]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv62-inter001-")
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
shutil.copyfile(Path(__file__).with_name("review.gd"), project / "review.gd")
os.environ["ART05"] = out.as_posix()
for size in ("900x700","960x720","1280x900","1920x1080"):
    os.environ["ART_SIZE"] = size
    log = out / (size+".log")
    result = isolated(cmd + ["--rendering-method","forward_plus","--rendering-driver","d3d12","--fixed-fps","60","--resolution",size,"--script","res://review.gd","--log-file",str(log)], project, 90)
    data = log.read_text(encoding="utf8")
    print(size,result,data[-450:])
    if result or "ERROR" in data or "SEAL_OK" not in data:
        raise RuntimeError(log)
