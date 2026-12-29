import os,runpy,shutil,subprocess,uuid,hashlib,json,sys
from pathlib import Path
root=Path(__file__).resolve().parents[3]
isolated=runpy.run_path(str(root/"tests/beta_sprint/mv30_space009/run_isolated.py"))["isolated"]
out=Path("E:/godot/qa/mv36-art005-"+uuid.uuid4().hex[:10])
out.mkdir()
print(out,flush=True)
project=out/"project"
engine="E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe"
for key in ("APPDATA","LOCALAPPDATA","USERPROFILE","TEMP","TMP"):
    p=out/key
    p.mkdir()
    os.environ[key]=str(p)
shutil.copytree("E:/godot/qa/mv34-design13-00-green01/project",project)
for name in ["game","foundation","experiments","prototype","tests/beta_sprint/mv36_art005","tests/beta_sprint/mv33_rt01","tests/beta_sprint/spatial_formal","tests/playtest"]:
    shutil.copytree(root/name,project/name,dirs_exist_ok=True)
module=project/"game/levels/mutsumi/batch_01/levels_3d/endpoint_pair.gd"
os.environ["MV33_RT01"]=out.as_posix()
script="mv36_art005/probe.gd"
args=[engine,"--path",str(project),"--resolution","1280x900","--audio-driver","Dummy","--log-file",str(out/"run.log"),"--script","res://tests/beta_sprint/"+script,"--","--evidence-dir="+str(out),"--shell-save=user://native_menu/recheck.json"]
code=isolated(args,project,240)
(out/"receipt.json").write_text(json.dumps(dict(args=args,exit=code,sha256=hashlib.sha256(module.read_bytes()).hexdigest()),indent=2))
sys.exit(code)
