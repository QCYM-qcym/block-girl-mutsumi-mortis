from pathlib import Path
import os,sys,subprocess,json,hashlib,shutil,re
sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'tests/beta_sprint/mv30_space009'))
from run_isolated import isolated
out=Path(sys.argv[1]).resolve()
assert out.parent==Path('E:/godot/qa') and out.name.startswith('mv74-space009-')
out.mkdir(exist_ok=False)
renderer=sys.argv[2]
assert renderer in ['forward_plus','gl_compatibility']
from instrument import patch
engine=Path('E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(engine)=='ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424'
for k in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
 p=out/'profile'/k;p.mkdir(parents=True);os.environ[k]=str(p)
os.environ['MV74_SPACE009']=out.as_posix()
names=subprocess.check_output(['git','ls-files','-z','--','game','foundation','experiments','production','prototype','tools','project.godot','default_bus_layout.tres','icon.svg','icon.svg.import'],cwd=ROOT).decode().strip('\0').split('\0')
names+=['game/levels/mutsumi/spatial_chapter/visuals/presentation_geometry_read.gd','tests/beta_sprint/mv74_space009/probe.gd','tests/beta_sprint/mv74_space009/meter.gd']
project=out/'project'
for n in names:
 p=project/n;p.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/n,p)
sources={n:sha(ROOT/n) for n in names}
(out/'sources.json').write_text(json.dumps(sources,indent=2),encoding='utf8')
patches=patch(project)
(out/'patches.json').write_text(json.dumps(patches,indent=2),encoding='utf8')
patched={n:sha(project/n) for n in names}
cmd=[str(engine),'--path',str(project),'--audio-driver','Dummy']
imp=isolated(cmd+['--headless','--editor','--import','--log-file',str(out/'import.log')],project,240)
assert imp==0
imported={n:sha(project/n) for n in names}
import_changes=[n for n in names if imported[n]!=patched[n]]
assert all(n.endswith('.import') for n in import_changes)
import_diagnostics=re.findall(r'^.*(?:ERROR:|WARNING:).*$',(out/'import.log').read_text('utf8'),re.M)
assert all('icons_source.svg' in line or 'ImageLoaderSVG:' in line for line in import_diagnostics)
code=isolated(cmd+['--rendering-method',renderer,'--rendering-driver','d3d12' if renderer=='forward_plus' else 'opengl3','--windowed','--resolution','960x720','--log-file',str(out/'run.log'),'--script','res://tests/beta_sprint/mv74_space009/probe.gd'],project,660)
r=json.loads((out/'report.json').read_text('utf8')) if (out/'report.json').exists() else {}
diag=re.findall(r'^.*(?:ERROR:|WARNING:|FAIL:).*$',(out/'run.log').read_text('utf8'),re.M)
drift=[n for n in names if sha(ROOT/n)!=sources[n] or sha(project/n)!=imported[n]]
ok=code==0 and not diag and not drift and r.get('checks',0)>0 and r.get('failures')==[] and len(r.get('rows',[]))==12
screenshots={f['screenshot']:sha(out/f['screenshot']) for f in r.get('rows',[]) if f['screenshot']}
(out/'screenshots.json').write_text(json.dumps(screenshots,indent=2),encoding='utf8')
meta=dict(renderer=renderer,base='c4c987a187aa824f3184b7b7bcb4b195d192a503',import_changes=import_changes,import_diagnostics=import_diagnostics,exit=code,checks=r.get('checks'),trials=len(r.get('rows',[])),screenshots=len(screenshots),diagnostics=diag,source_drift=drift,passed=ok,desktop='private never switched',os_input=False,engine_sha256=sha(engine))
(out/'process.json').write_text(json.dumps(meta,indent=2),encoding='utf8');print(meta)
raise SystemExit(0 if ok else 1)
