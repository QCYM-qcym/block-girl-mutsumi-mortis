"""Isolated owned Godot 4.7.2 verification; never imports the developer worktree.
Usage: python run.py [--graphical]. Graphical mode uses one hidden owned process,
an offscreen SubViewport, Dummy audio, disabled host and GUI input; no OS input.
"""
import os,sys,subprocess,json,hashlib,datetime,uuid,shutil
from pathlib import Path
SOURCE=Path(__file__).resolve().parents[3]
ENGINE=Path('E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe')
GRAPHICAL='--graphical' in sys.argv
RED_CONTROL='--red-control' in sys.argv
QA=Path('E:/godot/qa')/('mv30-art005-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S')+'-'+uuid.uuid4().hex[:8])
QA.mkdir(parents=True,exist_ok=False);PROJECT=QA/'project';PROJECT.mkdir();PROFILE=QA/'profile';PROFILE.mkdir()
PATHS=['foundation','game/feel','game/levels/mutsumi/spatial_chapter','game/shell/visual_01','experiments/game_feel_01/host','experiments/game_feel_01/maps','experiments/spatial_puzzle_batch_01/host','experiments/spatial_puzzle_batch_01/maps','production/experimental/game_feel_01/audio','production/ui/beta_shell_01/fonts','production/ui/beta_shell_01/icons','tests/beta_sprint/mv30_art005','default_bus_layout.tres']
def git(*args):return subprocess.check_output(['git','-C',str(SOURCE),*args],text=True,encoding='utf8').strip()
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
files=git('ls-files','--cached','--others','--exclude-standard','--',*PATHS).splitlines();manifest=[]
for rel in files:
 src=SOURCE/rel
 if not src.is_file():continue
 dst=PROJECT/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,dst);manifest.append({'path':rel,'sha256':sha(dst)})
if RED_CONTROL:
 # Behavioral negative control in the disposable project only. It still runs
 # the real maps/Runtime/Host, but deliberately supplies no mechanism artwork.
 absent=PROJECT/'game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd'
 absent.parent.mkdir(parents=True,exist_ok=True)
 absent.write_text('extends Node\nfunc bind(_host:Node)->void: pass\nfunc close()->void: pass\nfunc snapshot()->Dictionary: return {"bound":false,"marker_count":0,"records":[],"scope":{}}\n','utf8')
(QA/'source_manifest.json').write_text(json.dumps({'base':'d2dcf255601622e56879d48a1db09d824a831f1b','head':git('rev-parse','HEAD'),'branch':git('branch','--show-current'),'dirty':git('status','--short'),'files':manifest},ensure_ascii=False,indent=2),'utf8')
# This config exists only in the new QA copy, never in the owner/integration tree.
(PROJECT/'project.godot').write_text('''config_version=5
[application]
config/name="MV30 Art005 Isolated Mechanism Verification"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
[rendering]
renderer/rendering_method="gl_compatibility"
environment/defaults/default_clear_color=Color(0.12,0.19,0.22,1)
''','utf8')
env=os.environ.copy();env.update({'APPDATA':str(PROFILE),'LOCALAPPDATA':str(PROFILE),'MV30_ART_EVIDENCE':str(QA),'MV30_ART_GRAPHICAL':'1' if GRAPHICAL else '0'})
si=subprocess.STARTUPINFO();si.dwFlags|=subprocess.STARTF_USESHOWWINDOW;si.wShowWindow=0
def run(label,args,timeout=150):
 cmd=[str(ENGINE),*args];(QA/(label+'.command.json')).write_text(json.dumps(cmd,ensure_ascii=False,indent=2),'utf8')
 with (QA/(label+'.out.log')).open('wb') as out,(QA/(label+'.err.log')).open('wb') as err:
  p=subprocess.run(cmd,env=env,stdout=out,stderr=err,timeout=timeout,startupinfo=si,creationflags=subprocess.CREATE_NO_WINDOW)
 text=(QA/(label+'.out.log')).read_text('utf8',errors='replace')+(QA/(label+'.err.log')).read_text('utf8',errors='replace')
 print(label,p.returncode,str(QA),flush=True)
 if p.returncode or any(s in text for s in ['SCRIPT ERROR:','ERROR:','FAIL:']):
  print(text[-10000:]);raise SystemExit(1)
 return text
print('EVIDENCE',str(QA),flush=True)
version=run('version',['--version']);assert version.startswith('4.7.2.'),version
run('import',['--headless','--audio-driver','Dummy','--path',str(PROJECT),'--editor','--import'])
args=['--audio-driver','Dummy','--path',str(PROJECT),'--script','res://tests/beta_sprint/mv30_art005/test_accents.gd']
if GRAPHICAL:args[:0]=['--rendering-method','gl_compatibility','--position','-32000,-32000','--resolution','1280x720']
else:args.insert(0,'--headless')
run('graphical' if GRAPHICAL else 'headless',args,180)
report=json.loads((QA/('graphical_report.json' if GRAPHICAL else 'report.json')).read_text('utf8'));assert report['status']=='PASS',report
assert not [x['path'] for x in manifest if sha(SOURCE/x['path'])!=x['sha256']],'Source changed during test'
print('VERIFIED',report['checks'],'checks',len(report['captures']),'captures',str(QA),flush=True)
