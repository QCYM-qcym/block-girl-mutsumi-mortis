"""Isolated copy/profile runner. Never changes the source project or public save."""
from pathlib import Path
from datetime import datetime, timezone
import argparse, hashlib, json, os, shutil, subprocess
from receipt import failures,chain_failures

ROOT=Path(__file__).resolve().parents[3]
BASE="d2dcf255601622e56879d48a1db09d824a831f1b"
ENGINE=Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
COPY_ROOTS=["foundation","game","experiments","prototype","production","tools","tests/playtest","tests/beta_sprint/shell_batch_02","tests/beta_sprint/spatial_formal","tests/beta_sprint/mv30_quality03"]

def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def write(p,value): p.write_bytes((json.dumps(value,ensure_ascii=False,indent=2)+"\n").encode("utf-8"))
def git(*args): return subprocess.check_output(["git","-C",str(ROOT),*args]).decode("utf-8").strip()

def prepare(out,cache):
    out.mkdir(parents=True,exist_ok=False)
    project=out/"project";project.mkdir()
    for folder in COPY_ROOTS:
        shutil.copytree(ROOT/folder,project/folder,ignore=shutil.ignore_patterns("__pycache__"))
    for p in ROOT.iterdir():
        if p.is_file() and p.name!=".git": shutil.copy2(p,project/p.name)
    if cache:
        shutil.copytree(cache,project/".godot")
    write(out/"copy.json",{"base":BASE,"worktree":str(ROOT),"project":str(project),"cache_copy_from":str(cache) if cache else None,"cache_is_linked":False})

def run(out,stage,engine,baseline=False):
    project=out/"project";logdir=out/stage;logdir.mkdir(exist_ok=False)
    profile=out/"profile";env=os.environ.copy()
    for key,leaf in [("APPDATA","Roaming"),("LOCALAPPDATA","Local"),("TEMP","Temp"),("TMP","Temp")]:
        p=profile/leaf;p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
    script="tests/beta_sprint/spatial_formal/shell_lifecycle.gd" if baseline else "tests/beta_sprint/mv30_quality03/progression.gd"
    phase="continue" if stage in ["continue","cold"] else "fresh"
    args=[str(engine),"--headless","--audio-driver","Dummy","--path",str(project),"--script","res://"+script,"--","--phase="+phase,"--campaign-stage="+stage,"--shell-save=user://beta_sprint/spatial_formal/mv30_quality03.json","--evidence-dir="+str(logdir)]
    files={p.relative_to(project).as_posix():sha(p) for p in project.rglob("*") if p.is_file() and ".godot" not in p.relative_to(project).parts}
    def saves():return {p.relative_to(profile).as_posix():sha(p) for p in profile.rglob("*") if p.is_file() and (p.name.endswith('.json') or p.name.endswith('.json.bak'))}
    before=saves()
    version=subprocess.run([str(engine),"--version"],capture_output=True,timeout=15,creationflags=subprocess.CREATE_NO_WINDOW).stdout.decode("utf-8").strip()
    record={"stage":stage,"base":BASE,"execution_head":git("rev-parse","HEAD"),"arguments":args,"engine_sha256":sha(engine),"engine_version":version,"started_utc":datetime.now(timezone.utc).isoformat(),"sources":files,"launcher_sources":{Path(__file__).name:sha(Path(__file__)),"receipt.py":sha(Path(__file__).with_name('receipt.py'))},"profile":str(profile),"save_files_before":before,"baseline":baseline}
    previous=None
    if not baseline:
        if not version.startswith('4.7.2.'):
            write(logdir/'process.json',{**record,'status':'FAIL','admission_failures':['formal run requires original4.7.2']});return 1
        if stage!='fresh':
            previous_stage={'continue':'fresh','cold':'continue'}[stage]
            previous_path=out/previous_stage/'process.json'
            try:previous=json.loads(previous_path.read_text(encoding='utf-8'))
            except (OSError,ValueError):previous={}
            if (previous.get('status')!='PASS' or failures(previous,previous_stage) or previous.get('engine_sha256')!=record['engine_sha256'] or previous.get('sources')!=files or previous.get('save_files_after')!=before):
                write(logdir/'process.json',{**record,'status':'FAIL','admission_failures':['previous stage/source/engine/save chain not verified']});return 1
    with (logdir/"stdout.log").open("wb") as stdout,(logdir/"stderr.log").open("wb") as stderr:
        proc=subprocess.Popen(args,cwd=project,env=env,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
        record["pid"]=proc.pid;write(logdir/"running.json",record)
        try:code=proc.wait(timeout=240)
        except subprocess.TimeoutExpired:proc.kill();proc.wait();code="TIMEOUT"
    reportfile=logdir/("shell_"+phase+"_report.json")
    try:report=json.loads(reportfile.read_text(encoding="utf-8-sig")) if reportfile.exists() else {}
    except (ValueError,UnicodeError):report={}
    if not isinstance(report,dict):report={}
    after_files={p.relative_to(project).as_posix():sha(p) for p in project.rglob("*") if p.is_file() and '.godot' not in p.relative_to(project).parts}
    record.update(exit_code=code,report=report,stderr_bytes=(logdir/"stderr.log").stat().st_size,source_drift=[p for p in sorted(set(files)|set(after_files)) if files.get(p)!=after_files.get(p)],save_files_after=saves(),finished_utc=datetime.now(timezone.utc).isoformat())
    record["admission_failures"]=failures(record,stage) if not baseline else ([] if code==0 and report.get("checks",0)>0 and report.get("failures")==[] and record["stderr_bytes"]==0 and record["source_drift"]==[] else ["baseline failed"])
    if not baseline:
        user_dir=report.get("user_data_dir")
        actual=Path(user_dir) if isinstance(user_dir,str) and user_dir else None
        if actual is None or not actual.resolve().is_relative_to(profile.resolve()):record["admission_failures"].append("actual profile escaped isolation")
        if report.get("display")!="headless":record["admission_failures"].append("unexpected GUI")
        if previous is not None:record['admission_failures']+=chain_failures(previous,record)
    record["status"]="PASS" if not record["admission_failures"] else "FAIL"
    write(logdir/"process.json",record)
    print(json.dumps({k:record[k] for k in ["stage","status","pid","exit_code","stderr_bytes","source_drift"]}))
    return 0 if record["status"]=="PASS" else 1

if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("stage",choices=["prepare","fresh","continue","cold"]);p.add_argument("--out",type=Path,required=True);p.add_argument("--engine",type=Path,default=ENGINE);p.add_argument("--cache",type=Path);p.add_argument("--baseline",action="store_true");a=p.parse_args()
    if a.stage=="prepare":prepare(a.out,a.cache)
    else:raise SystemExit(run(a.out,a.stage,a.engine,a.baseline))
