"""Validate the completed native-route matrix and compare to the corrected baseline."""
import argparse, hashlib, json, pathlib
p=argparse.ArgumentParser()
p.add_argument('--baseline',required=True)
p.add_argument('--result',required=True)
a=p.parse_args()
repo=pathlib.Path(__file__).resolve().parents[3]
red_dir,green_dir=pathlib.Path(a.baseline),pathlib.Path(a.result)
red,green=[json.loads((d/'report.json').read_text(encoding='utf-8')) for d in (red_dir,green_dir)]
assert not green['failures'], green['failures'][:30]
assert green['renderer']=='forward_plus'
assert green['motion_frames']>0
stages={
 'world_shift_gate_lab':['start']+[f'solution_{n}' for n in range(3)],
 'orientation_loop_lab':['start','feedback']+[f'solution_a_{n}' for n in range(3)],
 'face_lock_lab':['start']+[f'solution_{n}' for n in range(5)],
 'perspective_fork_lab':['start']+[f'solution_east_{n}' for n in range(3)]+[f'solution_south_{n}' for n in range(8)],
 'rubik_spatial_puzzle_01':['start']+[f'solution_east_{n}' for n in range(8)]+[f'solution_south_{n}' for n in range(13)]}
expected={(m,s,(w,h),q) for m,ss in stages.items() for s in ss for w,h in [(960,720),(1280,720),(1920,1080)] for q in range(4)}
actual={(r['map'],r['stage'],tuple(r['size']),r['q']) for r in green['rows']}
assert expected==actual,(expected-actual,actual-expected)
assert len(green['rows'])==len(expected)==588
assert len(list(green_dir.glob('*.png')))==588
old={r['name']:r for r in red['rows']}
assert len(red['failures'])==3 and all('orientation_loop_lab_feedback_' in f for f in red['failures'])
metrics={}
for m in stages:
    rows=[r for r in green['rows'] if r['map']==m]
    worlds=sorted({r['world'] for r in rows})
    assert worlds==([0] if m in ['orientation_loop_lab','perspective_fork_lab'] else [0,1])
    scale=[old[r['name']]['camera_size']/r['camera_size'] for r in rows if r['stage']=='start']
    if m in ['perspective_fork_lab','rubik_spatial_puzzle_01']: assert min(scale)>1.05,(m,scale)
    metrics[m]={'cases':len(rows),'worlds':worlds,'start_linear_scale_min':min(scale),'start_linear_scale_max':max(scale)}
hashes={}
for path in ['game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd','tests/beta_sprint/mv32_space009/framing.gd']:
    current=hashlib.sha256((repo/path).read_bytes()).hexdigest()
    assert current==hashlib.sha256((green_dir/'project'/path).read_bytes()).hexdigest(),path
    hashes[path]=current
summary={'matrix_cases':588,'checks':green['checks'],'failures':0,'motion_frames':green['motion_frames'],
         'maps':metrics,'source_sha256':hashes,'baseline_failures':3,'renderer':green['renderer'],'human_qa':'NOT_RUN'}
(green_dir/'comparison.json').write_text(json.dumps(summary,indent=2),encoding='utf-8')
print(json.dumps(summary,indent=2))
