import hashlib, os, shutil, sys
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tests/beta_sprint/mv30_space009"))
from run_isolated import isolated

engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
assert hashlib.sha256(engine.read_bytes()).hexdigest() == "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
out = Path(sys.argv[1]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv68-art005-")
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
shader=Path("game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gdshader")
(out/"receipt.json").write_text(json.dumps(dict(head=subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip(),script_sha256=hashlib.sha256((project/shader.with_name("mechanism_accents.gd")).read_bytes()).hexdigest(),shader_sha256=hashlib.sha256((project/shader).read_bytes()).hexdigest(),probe_sha256=hashlib.sha256(Path(__file__).with_name("audit.gd").read_bytes()).hexdigest()),indent=2))
cmd = [str(engine),"--path",str(project),"--audio-driver","Dummy"]
if isolated(cmd + ["--headless","--import","--log-file",str(out/"import.log")],project,180):
    raise RuntimeError("Import failed")
shutil.copyfile(Path(__file__).with_name("audit.gd"), project / "audit.gd")
os.environ["MV30_ART_EVIDENCE"]=out.as_posix()
os.environ["MV30_ART_GRAPHICAL"]="0"
shutil.copyfile(root/"tests/beta_sprint/mv30_art005/test_accents.gd",project/"legacy.gd")
if isolated(cmd + ["--headless","--fixed-fps","60","--log-file",str(out/"legacy.log"),"--script","res://legacy.gd"],project,180):
    raise RuntimeError("MV30 contract")
for method,driver in [('forward_plus','d3d12'),('gl_compatibility','opengl3')]:
    folder = out / method
    folder.mkdir()
    os.environ["ART05"] = folder.as_posix()
    log = folder / "run.log"
    code = isolated(cmd + ["--fixed-fps","60","--rendering-method",method,
        "--rendering-driver",driver,"--script","res://audit.gd","--log-file",str(log)],project,180)
    data = log.read_text(encoding="utf8")
    print(method, code, data[-500:],flush=True)
    if code or "AUDIT_DONE" not in data:
        raise RuntimeError(log)
