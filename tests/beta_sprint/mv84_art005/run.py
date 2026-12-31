import hashlib, os, shutil, sys
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tests/beta_sprint/mv30_space009"))
from run_isolated import isolated

engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
assert hashlib.sha256(engine.read_bytes()).hexdigest() == "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
probe='audit.gd'
out = Path(sys.argv[1]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv84-art005-")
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
protected=[root/'game/shell/visual_02/showcase_ground.gdshader',root/"game/shell/visual_02/menu_iris.gd",root/"game/shell/visual_02/menu_view.gd",root/'project.godot',root/'game/shell/visual_02/character_backdrop.gd',*sorted((root/'production/art_3d').glob('BG_CH*/export/*.glb'))]
assert len(protected)==7
(out/'receipt.json').write_text(json.dumps(dict(head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),camera=hashlib.sha256((project/"game/shell/visual_02/character_backdrop.gd").read_bytes()).hexdigest(),probe=hashlib.sha256(Path(__file__).with_name(probe).read_bytes()).hexdigest()),indent=2))
def digest():
    return {p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in protected}
prior=digest()
cmd = [str(engine),"--path",str(project),"--audio-driver","Dummy"]
if isolated(cmd + ["--headless","--import","--log-file",str(out/"import.log")],project,180):
    raise RuntimeError("Import failed")
shutil.copyfile(Path(__file__).with_name(probe), project / "audit.gd")
for method,driver in [('forward_plus','d3d12'),('gl_compatibility','opengl3')]:
  for mode in ["native","shadow_off"]:
    os.environ["MV84_MODE"]=mode
    folder = out / (method+"_"+mode)
    folder.mkdir()
    os.environ["MV84_CHECK"] = folder.as_posix()
    log = folder / "run.log"
    code = isolated(cmd + ["--fixed-fps","60","--rendering-method",method,
        "--rendering-driver",driver,"--script","res://audit.gd","--log-file",str(log)],project,180)
    data = log.read_text(encoding="utf8")
    print(method, code, data[-500:],flush=True)
    if code or "AUDIT_DONE" not in data or "ERROR:" in data or "WARNING:" in data or "leaked" in data:
        raise RuntimeError(log)

assert prior==digest()
assert all(hashlib.sha256((project/k).read_bytes()).hexdigest()==v for k,v in prior.items())
(out/'protected.json').write_text(json.dumps(prior,indent=2))

result=subprocess.run([sys.executable,"-B",str(Path(__file__).with_name("review.py")),str(out)],check=False)
sys.exit(result.returncode if (out/"summary.json").is_file() else 2)
