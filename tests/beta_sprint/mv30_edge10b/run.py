"""Isolated background headless audit; does not import into the Owner worktree."""
import datetime, hashlib, json, os, pathlib, re, shutil, subprocess, sys
root = pathlib.Path(__file__).resolve().parents[3]
out = pathlib.Path('E:/godot/qa') / ('mv30-edge10b-' + datetime.datetime.now().strftime('%Y%m%d-%H%M%S'))
out.mkdir(parents=True, exist_ok=False)
project = out / 'execution'
project.mkdir()
engine = pathlib.Path(sys.argv[1] if len(sys.argv)>1 else 'E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe')
paths = subprocess.check_output(['git','ls-files','--','foundation','game','experiments','production','icon.svg'],cwd=root,text=True).splitlines()
paths += ['tests/beta_sprint/mv30_edge10b/test_feedback.gd','tests/beta_sprint/mv30_edge10b/run.py']
sources = {}
classes = []
for rel in paths:
    src = root/rel
    if not src.is_file(): continue
    dst = project/rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src,dst)
    sources[rel] = hashlib.sha256(src.read_bytes()).hexdigest()
    if src.suffix=='.gd':
        text=src.read_text(encoding='utf-8-sig')
        name=re.search(r'^class_name\s+(\w+)',text,re.M)
        base=re.search(r'^extends\s+(\w+)',text,re.M)
        if name: classes.append('{"base": &"%s", "class": &"%s", "icon": "", "is_abstract": false, "is_tool": %s, "language": &"GDScript", "path": "res://%s"}'%(base[1] if base else 'RefCounted',name[1],'true' if '@tool' in text else 'false',rel))
# Script class discovery without a broad editor import. Original project untouched.
(project/'.godot').mkdir()
(project/'.godot/global_script_class_cache.cfg').write_text('list=Array[Dictionary](['+',\n'.join(classes)+'])',encoding='utf-8')
(project/'project.godot').write_text('config_version=5\n[application]\nconfig/name="MV30 Edge isolated audit"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',encoding='utf-8')
profile=out/'profile'
profile.mkdir()
env=os.environ.copy()
for key in ['APPDATA','LOCALAPPDATA','USERPROFILE','HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','TEMP','TMP']:
    path=profile/key
    path.mkdir()
    env[key]=str(path)
env['EDGE_EVIDENCE']=str(out)
command=[str(engine),'--headless','--verbose','--path',str(project),'--max-fps','120','--script','res://tests/beta_sprint/mv30_edge10b/test_feedback.gd']
if len(sys.argv)>2 and sys.argv[2]=='tail': command+=['--','--tail-only']
record={'head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),'dirty':subprocess.check_output(['git','status','--porcelain'],cwd=root,text=True),'engine_sha256':hashlib.sha256(engine.read_bytes()).hexdigest(),'command':command,'sources':sources,'doubles':[]}
with (out/'stdout.log').open('w') as stdout, (out/'stderr.log').open('w') as stderr:
    child=subprocess.Popen(command,env=env,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
    record['pid']=child.pid
    try: record['exit_code']=child.wait(timeout=850)
    except subprocess.TimeoutExpired:
        child.kill(); child.wait(); record['exit_code']='TIMEOUT'
record['source_drift']=[p for p,h in sources.items() if hashlib.sha256((root/p).read_bytes()).hexdigest()!=h]
record['stderr']=(out/'stderr.log').read_text()
report=json.loads((out/'report.json').read_text()) if (out/'report.json').exists() else {}
record['status']='PASS' if record['exit_code']==0 and not record['stderr'] and not record['source_drift'] and report.get('checks',0)>0 and not report['failures'] else 'FAIL'
(out/'process.json').write_text(json.dumps(record,indent=2))
print(out)
print(record['status'],record['exit_code'])
print((out/'stdout.log').read_text()[-4000:])
print(record['stderr'][-4000:])
sys.exit(0 if record['status']=='PASS' else 1)
