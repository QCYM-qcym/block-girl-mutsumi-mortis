import pathlib, shutil, subprocess, os, json, hashlib, sys
ROOT=pathlib.Path(__file__).resolve().parents[3]
OUT=pathlib.Path(sys.argv[1]); OUT.mkdir(parents=True,exist_ok=False)
PROJECT=OUT/'project';PROJECT.mkdir()
for rel in ['game','foundation','experiments','production','prototype']:
 shutil.copytree(ROOT/rel,PROJECT/rel,ignore=shutil.ignore_patterns('.godot','__pycache__'))
shutil.copytree(ROOT/'tests/beta_sprint/mv30_audio11',PROJECT/'tests/beta_sprint/mv30_audio11')
for p in ROOT.iterdir():
 if p.is_file() and p.suffix in ['.godot','.svg','.tres']: shutil.copy2(p,PROJECT/p.name)
engine=pathlib.Path(sys.argv[2]);profile=OUT/'profile';profile.mkdir()
env=os.environ.copy();env.update(APPDATA=str(profile),LOCALAPPDATA=str(profile),XDG_DATA_HOME=str(profile))
source_hashes={str(p.relative_to(PROJECT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in PROJECT.rglob('*') if p.is_file()}
rows=[]
for label,args in [('import',['--editor','--import']),('menu_timed',['--quit-after','180']),('menu_graceful',['--script','res://tests/beta_sprint/mv30_audio11/menu_quit.gd'])]:
 cmd=[str(engine),'--headless','--verbose','--path',str(PROJECT)]+args
 with (OUT/(label+'.stdout.log')).open('wb') as out,(OUT/(label+'.stderr.log')).open('wb') as err:
  child=subprocess.Popen(cmd,env=env,stdout=out,stderr=err)
  try:code=child.wait(timeout=150)
  except subprocess.TimeoutExpired:child.kill();code=child.wait()
 rows.append({'label':label,'command':cmd,'pid':child.pid,'exit_code':code})
 print(label,code)
(OUT/'process.json').write_text(json.dumps({'head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),'rows':rows,'execution_source_sha256':source_hashes,'engine_sha256':hashlib.sha256(engine.read_bytes()).hexdigest(),'runner_sha256':hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),'fixture_kind':'ISOLATED_REAL_MENU_TIMED_EXIT','display':'headless','human_qa':'NOT_RUN'},indent=2),encoding='utf-8')
