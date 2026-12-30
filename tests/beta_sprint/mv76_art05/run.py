import hashlib, os, shutil, sys
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tests/beta_sprint/mv30_space009"))
from run_isolated import isolated

engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
assert hashlib.sha256(engine.read_bytes()).hexdigest() == "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
out = Path(sys.argv[1]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv76-art05-")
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
import subprocess
path = 'game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader'
before = subprocess.check_output(['git','show','b73513ff793bdd1566a3caf46b15dcd70c02aec7:'+path],cwd=root)
if '--baseline' in sys.argv:
    (project/path).write_bytes(before)
if before.split() != (project/path).read_bytes().split():
    (out/'original.txt').write_bytes(before)
cmd = [str(engine),"--path",str(project),"--audio-driver","Dummy"]
if isolated(cmd + ["--headless","--import","--log-file",str(out/"import.log")],project,180):
    raise RuntimeError("Import failed")
shutil.copyfile(Path(__file__).with_name("capture.gd"), project / "capture.gd")
os.environ["ART05"] = out.as_posix()
for method,driver in [('gl_compatibility','opengl3'),('forward_plus','d3d12')]:
    folder = out / method
    folder.mkdir()
    os.environ["METHOD"] = method
    for size in ("960x720",):
        os.environ["ART_SIZE"] = size
        log = folder / (size+".log")
        result = isolated(cmd + ["--rendering-method",method,"--rendering-driver",driver,
            "--disable-vsync","--fixed-fps","60","--resolution",size,"--script","res://capture.gd","--log-file",str(log)],project,180)
        data = log.read_text(encoding="utf8")
        print(method,size,result,data[-100:],flush=True)
        if result or "ERROR" in data or "SKY_OK" not in data:
            raise RuntimeError(log)
