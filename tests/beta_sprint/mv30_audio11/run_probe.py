import pathlib, shutil, subprocess, os, json, hashlib, sys, time, re
ROOT=pathlib.Path(__file__).resolve().parents[3]
OUT=pathlib.Path(sys.argv[1]);OUT.mkdir(parents=True,exist_ok=False)
PROJECT=OUT/'project';PROJECT.mkdir()
for rel in ['game/feel/audio','production/experimental/game_feel_01/audio','tests/beta_sprint/mv30_audio11']:
 shutil.copytree(ROOT/rel,PROJECT/rel,ignore=shutil.ignore_patterns('__pycache__'))
(PROJECT/'project.godot').write_text('config_version=5\n[application]\nconfig/name="Audio11LeakProbe"\n',encoding='utf-8')
engine=pathlib.Path(sys.argv[2])
profile=OUT/'profile';profile.mkdir()
env=os.environ.copy();env.update(APPDATA=str(profile),LOCALAPPDATA=str(profile),XDG_DATA_HOME=str(profile))
cmd=[str(engine),'--headless','--verbose','--path',str(PROJECT),'--script','res://tests/beta_sprint/mv30_audio11/probe.gd','--','--mode='+sys.argv[3]]
r=subprocess.run(cmd,env=env,capture_output=True,timeout=30)
(OUT/'stdout.log').write_bytes(r.stdout);(OUT/'stderr.log').write_bytes(r.stderr)
warnings=re.findall(rb'(?:WARNING: .*ObjectDB.*|Leaked instance: [^\r\n]+)',r.stdout+r.stderr)
count=len(re.findall(rb'Leaked instance:',r.stdout+r.stderr))
expected=[0,2] if sys.argv[3] in ['director','plain'] else [0]
source_hashes={str(p.relative_to(PROJECT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in PROJECT.rglob('*') if p.is_file()}
meta={'mode':sys.argv[3],'expected_leaked_instances':expected,'actual_leaked_instances':count,'observed_expected':r.returncode==0 and count in expected,'warnings':[x.decode(errors='replace') for x in warnings],'execution_source_sha256':source_hashes,'runner_sha256':hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),'fixture_kind':'ISOLATED_AUDIO_EXIT_DIAGNOSTIC','display':'headless','human_listening':'NOT_RUN','head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),'command':cmd,'exit_code':r.returncode,'engine_sha256':hashlib.sha256(engine.read_bytes()).hexdigest(),'audio_source_sha256':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in (ROOT/'game/feel/audio').glob('*.gd')}}
(OUT/'process.json').write_text(json.dumps(meta,indent=2),encoding='utf-8');print(json.dumps({k:meta[k] for k in ['mode','expected_leaked_instances','actual_leaked_instances','observed_expected']})); print(r.stderr.decode(errors='replace'));sys.exit(0 if meta['observed_expected'] else 1)
