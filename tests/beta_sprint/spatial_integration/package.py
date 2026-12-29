"""Immutable, exact Git source package plus declared existing Godot import artifacts."""
from pathlib import Path
from datetime import datetime, timezone
import hashlib, io, json, os, re, subprocess, sys, tarfile, tempfile, zipfile

root=Path(__file__).resolve().parents[3]
target=Path(sys.argv[1]).resolve()
mv30 = len(sys.argv)>2 and sys.argv[2]=='--mv30'
native_menu = mv30 or (len(sys.argv)>2 and sys.argv[2]=='--native-character-menu')
formal = native_menu or (len(sys.argv)>2 and sys.argv[2]=='--formal-chapter')
polish = len(sys.argv)>2 and sys.argv[2]=='--polish-03'
acceptance = (len(sys.argv)>2 and sys.argv[2]=='--acceptance-01') or polish
if len(sys.argv)>2 and not (acceptance or formal): raise SystemExit('Unknown package mode')
task = 'NATIVE_CHARACTER_MENU_01' if native_menu else 'SPATIAL_FORMAL_CHAPTER_01' if formal else 'SPATIAL_PUZZLE_BATCH_01_POLISH_AND_ACCEPTANCE_03' if polish else 'SPATIAL_PUZZLE_BATCH_01_ACCEPTANCE_01' if acceptance else 'SPATIAL_PUZZLE_BATCH_01_FULL_DEVELOPMENT'
receipt_folder = 'polish_03' if polish else 'acceptance_01' if acceptance else 'full-development'
archive=target.with_suffix('.zip')
if target.exists() or archive.exists(): raise SystemExit('Refusing to overwrite any QA package')
git=lambda *a: subprocess.check_output(['git','-C',str(root),*a])
if git('status','--porcelain').strip(): raise SystemExit('Build requires clean committed source')
head=git('rev-parse','HEAD').decode().strip()
config=git('show',head+':project.godot').decode('utf-8')
expected_scene = 'res://game/shell/game_feel_shell.tscn' if formal else 'res://experiments/spatial_puzzle_batch_01/ui/main.tscn'
expected_name = 'Mutsumi Veilshift - Spatial Formal Chapter 20261019' if formal else 'Mutsumi Veilshift - Spatial Full Development 20261012'
if f'run/main_scene="{expected_scene}"' not in config:
    raise SystemExit('Build requires committed spatial menu as Main Scene')
if f'config/name="{expected_name}"' not in config:
    raise SystemExit('Build requires isolated F5 project identity')
roots=['tools/foundation','docs/beta-sprint/game-feel/CORE_PLAYABLE_QUALITY_BINDINGS.json','docs/beta-sprint/spatial-puzzle-batch-01','foundation','game','production','prototype','experiments/game_feel_01','experiments/spatial_puzzle_batch_01','tests/beta_sprint/spatial_integration','tests/beta_sprint/spatial_owner_01','tests/beta_sprint/spatial_owner_09','tests/beta_sprint/spatial_owner_07','tests/beta_sprint/spatial_quality','tests/beta_sprint/spatial_runtime','tests/foundation','tests/shell','tests/playtest','tests/gameplay','tests/beta_sprint/shell_batch_02','tests/beta_sprint/game_feel_owner_01','tests/beta_sprint/game_feel_owner_10a','tests/beta_sprint/game_feel_owner_10b','tests/beta_sprint/ui_host_integration','tests/beta_sprint/pfall_integration','tests/beta_sprint/pfall_v2_integration','tests/beta_sprint/game_feel_full_slice','tests/beta_sprint/graphical_bridge_02','tests/beta_sprint/yellow_target_01','tests/beta_sprint/forward_drop_01','tests/beta_sprint/game_feel_owner_03','project.godot','default_bus_layout.tres','icon.svg','icon.svg.import']
if formal: roots += ['tests/beta_sprint/spatial_formal','docs/beta-sprint/spatial-formal-chapter-01']
if native_menu: roots += ['tests/beta_sprint/ui_motion_native','docs/beta-sprint/ui-motion-native-01']
if mv30:
    task='MV30_CHAPTER_PLAYABLE'
    roots=[path for path in roots if not path.startswith('docs/')]
    roots.append('docs/beta-sprint/mv30/QA_HANDOFF.md')
selected=git('ls-tree','-r','-z','--name-only',head,'--',*roots).decode('utf-8').split('\0')
selected=[p for p in selected if p and not any(s in p.split('/') for s in ['evidence','receipts','profile','__pycache__']) and not p.endswith(('.log','.zip','.tmp'))]
files=[]
required_paths = ['docs/beta-sprint/spatial-puzzle-batch-01/full-development/QA_HANDOFF.md','docs/beta-sprint/spatial-puzzle-batch-01/full-development/TEST_REPORT.md','experiments/spatial_puzzle_batch_01/ui/main.tscn']
if mv30:
    required_paths = ['docs/beta-sprint/mv30/QA_HANDOFF.md', expected_scene.removeprefix('res://'),
                      'game/shell/visual_02/lucide/LICENSE.txt','game/levels/mutsumi/spatial_chapter/guidance/guide_zh.json']
for required in required_paths:
    if required not in selected: raise SystemExit('Missing committed delivery input: '+required)
target.mkdir(parents=True,exist_ok=False)
project=target/'project'
payload=git('archive','--format=tar',head,*roots) # Stay below Windows command-line length.
with tarfile.open(fileobj=io.BytesIO(payload)) as source:
    for member in source:
        if not member.isfile() or member.name not in selected: continue
        destination=project/member.name
        if not destination.resolve().is_relative_to(project.resolve()): raise SystemExit('Archive path escaped build')
        data=source.extractfile(member).read()
        destination.parent.mkdir(parents=True,exist_ok=True)
        destination.write_bytes(data)
        files.append({'path':'project/'+member.name,'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'kind':'git_source'})

# Reuse existing compiled imports. No editor/import command rewrites frozen sources.
imports={}
import_metadata={}
for path in project.rglob('*.import'):
    metadata=path.read_text(encoding='utf-8-sig')
    source_match=re.search(r'source_file="res://([^"]+)"',metadata)
    for relative in re.findall(r'res://(\.godot/imported/[^"\s]+)',metadata):
        imports[relative]=source_match[1] if source_match else None
        import_metadata[relative]=path.relative_to(project)
owners=json.loads((root/'docs/beta-sprint/game-feel/WORKTREES.json').read_text(encoding='utf-8-sig'))['owners']
cache_roots=[root,Path('E:/godot/worktrees/block-girl-spatial-puzzle-batch-01'),Path('E:/godot/worktrees/block-girl-foundation-4-integration'),Path('E:/godot/beta-sprint-builds/beta_five_level_3d_20261009_01/project')]+[Path(x['worktree']) for x in owners]
for relative in sorted(imports):
    asset=imports[relative]
    candidates=[p/relative for p in cache_roots if asset and (p/asset).is_file() and (p/asset).read_bytes()==(project/asset).read_bytes() and (p/import_metadata[relative]).is_file() and (p/import_metadata[relative]).read_bytes()==(project/import_metadata[relative]).read_bytes()]
    source=next((p for p in candidates if p.is_file()),None)
    if source is None: raise SystemExit('Missing existing import artifact: '+relative)
    data=source.read_bytes();destination=project/relative
    destination.parent.mkdir(parents=True,exist_ok=True);destination.write_bytes(data)
    files.append({'path':'project/'+relative,'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'kind':'existing_import','source':str(source)})
for relative in ['.godot/global_script_class_cache.cfg']:
    source=root/relative
    if source.is_file():
        data=source.read_bytes();destination=project/relative
        destination.parent.mkdir(parents=True,exist_ok=True);destination.write_bytes(data)
        files.append({'path':'project/'+relative,'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'kind':'existing_cache'})
# Cached GLB resources refer to declared UIDs; a clean source archive has no editor cache.
# Copy a prior derived cache and verify every declared import using actual Godot APIs.
uid_rows=[]
for item in list(files):
    if item['kind']!='git_source': continue
    path=target/item['path']
    if path.suffix=='.import':
        metadata=path.read_text(encoding='utf-8-sig')
        uid=re.search(r'^uid="([^"\n]+)"',metadata,re.M)
        source=re.search(r'^source_file="([^"\n]+)"',metadata,re.M)
        if uid and source: uid_rows.append({'uid':uid[1],'path':source[1]})
uid_manifest=target/'UID_MANIFEST.json'
uid_manifest.write_text(json.dumps(uid_rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
uid_source=next((p/'.godot/uid_cache.bin' for p in [root,Path('E:/godot/worktrees/block-girl-game-feel-audio')]+cache_roots if (p/'.godot/uid_cache.bin').is_file()),None)
if uid_source is None: raise SystemExit('Missing existing UID cache')
(project/'.godot/uid_cache.bin').write_bytes(uid_source.read_bytes())
engine=Path(os.environ.get('MV_GODOT','D:/APP/steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'))
version=subprocess.check_output([str(engine),'--version'],text=True,timeout=20,creationflags=subprocess.CREATE_NO_WINDOW).strip()
if not version.startswith('4.7.2.'): raise SystemExit('Requires Godot 4.7.2. Set MV_GODOT to the verified engine.')
with tempfile.TemporaryDirectory(prefix='spatial_build_uid_') as scratch:
    env=os.environ.copy()
    for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']: env[key]=scratch
    args=[str(engine),'--headless','--path',str(project),'--script','res://tests/beta_sprint/spatial_integration/prepare_uid_cache.gd','--','--uid-manifest='+str(uid_manifest)]
    result=subprocess.run(args,env=env,capture_output=True,timeout=60,creationflags=subprocess.CREATE_NO_WINDOW)
(target/'CACHE_PREPARATION.stdout.log').write_bytes(result.stdout)
(target/'CACHE_PREPARATION.stderr.log').write_bytes(result.stderr)
if result.returncode!=0 or result.stderr: raise SystemExit('UID preparation failed; preserved candidate and raw logs')
validation=next((json.loads(line) for line in result.stdout.decode('utf-8').splitlines() if line.startswith('{')), {})
if validation.get('status')!='PASS' or validation.get('verified_import_uids')!=len({r['uid'] for r in uid_rows}): raise SystemExit('Missing full UID validation result')
for path,kind in [(uid_manifest,'declared_uid_manifest'),(project/'.godot/uid_cache.bin','verified_existing_uid_cache')]:
    data=path.read_bytes();files.append({'path':path.relative_to(target).as_posix(),'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'kind':kind,'cache_source':str(uid_source) if kind=='verified_existing_uid_cache' else 'exact committed import metadata'})
play='''param([string]$Godot="D:/APP/steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe", [switch]$Headless, [int]$QuitAfterFrames=0)
$ErrorActionPreference="Stop"
$uiProject=Join-Path $PSScriptRoot "project"
$uiProfile=Join-Path $PSScriptRoot "qa-profile"
$env:APPDATA=Join-Path $uiProfile "Roaming"
$env:LOCALAPPDATA=Join-Path $uiProfile "Local"
$env:TEMP=Join-Path $uiProfile "Temp"
$env:TMP=$env:TEMP
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
$spatialLaunchArgs=@("--path",$uiProject)
if ($Headless) { $spatialLaunchArgs+="--headless" }
if ($QuitAfterFrames -gt 0) { $spatialLaunchArgs+=@("--quit-after",[string]$QuitAfterFrames) }
& $Godot @spatialLaunchArgs
exit $LASTEXITCODE
'''
if mv30:
    play=play.replace('"D:/APP/steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"', '$env:MV_GODOT')
(target/'play.ps1').write_bytes(play.encode('utf-8'))
identity={'task':task,'kind':'SOURCE_PLAYABLE_REQUIRES_GODOT','integration_commit':head,'engine':'Godot 4.7.2','created_utc':datetime.now(timezone.utc).isoformat(),'main_scene':expected_scene,'base_contract_commit':'7442e8172e865d093ff1e73570d891f60d9134af','trajectory_contract_commit':'ec826753435458abc41cc365e4b57dba27767fbd','trajectory_contract':'docs/beta-sprint/game-feel/yellow-target-01/TRAJECTORY_CONTRACT_DELTA.md','profile':str(target/'qa-profile'),'source_receipt':None if formal else str(root/'docs/beta-sprint/spatial-puzzle-batch-01'/receipt_folder/'RECEIPT.json'),'runtime_profile':'SAVED_AUTHORING_SCHEMA_3_LOOP_FORK_AND_SCHEMA_4_GATE_LOCK_COMBINED','art':'Frozen existing approved assets; isolated BoxMesh experiment','human_qa':'NOT_RUN','formal_integration_branch':git('branch','--show-current').decode().strip() if formal else 'ISOLATED_SPATIAL_BATCH_BRANCH','formal_integration_ref':head if formal else git('rev-parse','integration/foundation-4-authoring').decode().strip(),'candidate_branch':git('branch','--show-current').decode().strip(),'art_expansion_01':'PENDING_USER_REVIEW; no formal replacement','files':files}
if formal:
    identity['source_handoff']='project/docs/beta-sprint/spatial-formal-chapter-01/QA_HANDOFF.md'
    identity['art']='Existing spatial greybox presentation; frozen approved sources unchanged; no pending candidate assets consumed'
if native_menu:
    identity['source_handoff']='project/docs/beta-sprint/ui-motion-native-01/QA_HANDOFF.md'
    identity['art']='Existing approved Wakaba/Mortis GLB character backdrop; original assets unchanged; A2 candidate not consumed'
if mv30:
    identity['source_handoff']='project/docs/beta-sprint/mv30/QA_HANDOFF.md'
    identity['engine_verified']=version
    identity.pop('trajectory_contract', None)
(target/'BUILD_IDENTITY.json').write_bytes((json.dumps(identity,ensure_ascii=False,indent=2)+'\n').encode('utf-8'))
(target/'README.md').write_bytes(('Spatial Puzzle Batch 01 experimental playable package. Requires Godot 4.7.2.\nExact source: '+head+'\nPowerShell: ./play.ps1\nOpen project/project.godot and press F5 for the five-entry experiment menu. Gate, Orientation Loop, Face Lock, Perspective Fork and Six Faces Combined are separate experiments, not L06-L08. WASD/arrows roll, Q/E camera, Space explicit World Shift, F same formal U_NEG edge movement, R Reset, Esc Pause, H optional hints. Only the formal Runtime grants moves and goals. Continue uses existing SaveStore and restores the selected lab start.\nThe original five-level Game Shell remains accessible. All user data for this launch is isolated under qa-profile. Old QA packages and saves are not overwritten. Human QA is NOT_RUN until actual 08 acceptance. Visuals are isolated experimental primitives and existing approved assets; frozen Art source is unchanged. See project/docs/beta-sprint/spatial-puzzle-batch-01/full-development/QA_HANDOFF.md and TEST_REPORT.md for measured evidence and limitations. Detailed raw evidence remains preserved in the source delivery worktree; this package includes their reports and source identities.\n').encode('utf-8'))
if formal:
    (target/'README.md').write_text('Mutsumi Veilshift - ten-level formal menu integration candidate. Requires Godot 4.7.2.\nSource: '+head+'\nLaunch play.ps1. It uses an isolated qa-profile. Original L01-L05 are preserved; S01-S05 follow L05 through normal completion/unlock, using the five verified spatial maps without rule or map edits. L06 design is reserved and unregistered. Continue restores the recent level start. New formal-shell Human QA remains NOT_RUN; previous experiment playthrough reports do not apply automatically to this new build. Floating-cube visual changes remain proposal-only; external Art incident files are not included.\n',encoding='utf-8')
if native_menu:
    (target/'README.md').write_text('Mutsumi Veilshift - native character menu candidate. Requires Godot 4.7.2.\nExact Git source: '+head+'\nLaunch play.ps1 from this new package; it uses an isolated qa-profile. The menu uses approved Wakaba/Mortis models with small idle/turn/lean motion and Surface/Inner palettes. Reduced Motion stops optional menu movement. Gameplay, progression and SaveStore remain the existing ten-level formal chapter. Menu display-world buttons do not change gameplay world. Runtime world controls gameplay/pause/settings colours. No pending A2 assets are consumed. Human QA NOT_RUN. See project/docs/beta-sprint/ui-motion-native-01/QA_HANDOFF.md for measured checks and limits. Old QA packages and user saves are preserved.\n',encoding='utf-8')
if mv30:
    (target/'README.md').write_text('MV30 QA source. Set MV_GODOT or pass -Godot to play.ps1. Godot 4.7.2 required.\nGit '+head+'\nSee '+identity['source_handoff']+'\n',encoding='utf-8')
if acceptance:
    readme=target/'README.md'
    readme.write_text(readme.read_text(encoding='utf-8').replace('Open project/project.godot and press F5 for the five-entry experiment menu.', 'For acceptance use play.ps1 only; it isolates this package profile from old editor and QA data.')+'\nAcceptance revision: SPATIAL-CARDINAL-01 keyboard input repair. Read project/docs/beta-sprint/spatial-puzzle-batch-01/acceptance_01/QA_HANDOFF.md for the current scope. Old QA records remain historical; fresh Human QA and graphical confirmation are pending.\n',encoding='utf-8')
if polish:
    readme=target/'README.md'
    readme.write_text(readme.read_text(encoding='utf-8').replace('Acceptance revision: SPATIAL-CARDINAL-01 keyboard input repair.', 'Polish03 revision: Goal/Reset feedback repair; Input P1 remains CLOSED.').replace('acceptance_01/QA_HANDOFF.md', 'polish_03/QA_HANDOFF.md').replace('fresh Human QA and graphical confirmation are pending.', 'Human QA is NOT_RUN (no eligible player); package graphical Goal/Reset recheck is tracked separately.'),encoding='utf-8')
with zipfile.ZipFile(archive,'x',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as output:
    for path in sorted(target.rglob('*')):
        if path.is_file(): output.write(path,path.relative_to(target))
with archive.open('rb') as stream: digest=hashlib.file_digest(stream,'sha256').hexdigest()
print(json.dumps({'path':str(target),'integration_commit':head,'files':len(files),'source_files':sum(x['kind']=='git_source' for x in files),'import_files':len(imports),'archive':str(archive),'archive_sha256':digest},ensure_ascii=False))
