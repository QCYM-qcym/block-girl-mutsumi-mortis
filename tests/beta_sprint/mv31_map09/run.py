from pathlib import Path
import subprocess,os,json,sys,hashlib
root=Path(__file__).resolve().parents[3]
out=Path('E:/godot/qa')/sys.argv[1];out.mkdir(parents=True,exist_ok=False)
engine=Path('E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe')
env=os.environ.copy()
for k in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
 env[k]=str(out/k);Path(env[k]).mkdir()
render='--render' in sys.argv
script='render_finish.gd' if render else 'test_finish.gd'
args=[str(engine),'--path',str(root),'--verbose','--audio-driver','Dummy']
args+=['--rendering-method','gl_compatibility','--position','-20000,-20000'] if render else ['--headless']
args+=['--script','res://tests/beta_sprint/mv31_map09/'+script,'--',str(out)]
if '--baseline' in sys.argv:args+=['--baseline']
startup=subprocess.STARTUPINFO();startup.dwFlags|=subprocess.STARTF_USESHOWWINDOW;startup.wShowWindow=0
r=subprocess.run(args,cwd=root,env=env,capture_output=True,timeout=120,startupinfo=startup,creationflags=subprocess.CREATE_NO_WINDOW)
(out/'stdout.log').write_bytes(r.stdout);(out/'stderr.log').write_bytes(r.stderr)
(out/'process.json').write_text(json.dumps({'args':args,'exit':r.returncode,'engine_sha256':hashlib.sha256(engine.read_bytes()).hexdigest()},indent=2),encoding='utf-8')
print(out,r.returncode,r.stdout.decode('utf-8',errors='replace')[-4500:],r.stderr.decode('utf-8',errors='replace'))
