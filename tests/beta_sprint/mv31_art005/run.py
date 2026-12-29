import os,runpy,shutil,subprocess,uuid,hashlib,json,sys
from pathlib import Path
root=Path(__file__).resolve().parents[3]
isolated=runpy.run_path(str(root/"tests/beta_sprint/mv30_space009/run_isolated.py"))["isolated"]
out=Path("E:/godot/qa/mv31-art005-"+uuid.uuid4().hex[:10])
out.mkdir()
print(out,flush=True)
project=out/"project"
engine="E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe"
for key in ("APPDATA","LOCALAPPDATA","USERPROFILE","TEMP","TMP"):
    p=out/key
    p.mkdir()
    os.environ[key]=str(p)
shutil.copytree("E:/godot/qa/mv30-00-repack-01/project",project)
for name in ["game","foundation","experiments","prototype","tests/beta_sprint/mv31_art005","tests/beta_sprint/mv30_art005"]:
    shutil.copytree(root/name,project/name,dirs_exist_ok=True)
module=project/"game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd"
os.environ["MV31_005"]=str(out)
mode=sys.argv[1] if len(sys.argv)>1 else "matrix"
script={"matrix":"mv31_art005/matrix.gd","hud":"ui_motion_native/test_hud.gd","host":"mv30_art005/test_accents.gd"}[mode]
os.environ["MV30_ART_EVIDENCE"]=str(out)
os.environ["MV30_ART_GRAPHICAL"]="1"
args=[engine,"--path",str(project),"--resolution","1280x720","--audio-driver","Dummy","--log-file",str(out/"run.log"),"--script","res://tests/beta_sprint/"+script,"--","--evidence-dir="+str(out),"--shell-save=user://native_menu/recheck.json"]
code=isolated(args,project,240)
(out/"receipt.json").write_text(json.dumps(dict(args=args,exit=code,sha256=hashlib.sha256(module.read_bytes()).hexdigest()),indent=2))
sys.exit(code)
