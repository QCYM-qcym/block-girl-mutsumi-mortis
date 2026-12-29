import hashlib,json,os,subprocess,sys
from pathlib import Path
root=Path(__file__).resolve().parents[3]
if not sys.argv[1].isalnum(): sys.exit(2)
out=Path("E:/godot/qa")/("mv34-audio11-"+sys.argv[1])
resume=len(sys.argv)==3 and sys.argv[2]=="next"
if not resume: out.mkdir(exist_ok=False)
engine=Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
env=os.environ.copy()
for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
    folder=out/key
    if not resume: folder.mkdir()
    env[key]=str(folder)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
findings=[]
for stage in (["next"] if resume else ["fresh","continue","cold","next"]):
    d=out/stage
    d.mkdir()
    env.update(MV34_OUT=str(d),MV34_STAGE=stage)
    script="next.gd" if stage=="next" else "audit.gd"
    cmd=[str(engine),"--headless","--audio-driver","Dummy","--verbose","--path",str(root),"--max-fps","60","--quit-after","12000","--script","res://tests/beta_sprint/mv34_audio11/"+script]
    meta=dict(head=subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip(),cmd=cmd,engine=sha(engine),script=sha(Path(__file__).with_name(script)),runner=sha(Path(__file__)))
    with (d/"stdout.log").open("wb") as stdout,(d/"stderr.log").open("wb") as stderr:
        child=subprocess.Popen(cmd,cwd=root,env=env,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
        meta.update(pid=child.pid,exit=child.wait())
    meta.update(stderr=(d/"stderr.log").stat().st_size,leaks=(d/"stdout.log").read_bytes().count(b"Leaked instance:"))
    (d/"process.json").write_text(json.dumps(meta,indent=2))
    if not (d/"audit.json").exists():sys.exit(2)
    r=json.loads((d/"audit.json").read_text(encoding="utf8"))
    print(stage,r["checks"],r["failures"],r["issues"],meta["stderr"],flush=True)
    findings.extend(r["issues"])
    if not r["finished"] or meta["leaks"] or meta["exit"] or meta["stderr"] or r["failures"]:sys.exit(1)
if findings: sys.exit(1)
