"""Compare captured matrices and bind their production/harness sources to the checkout."""
import argparse, hashlib, json, pathlib

p = argparse.ArgumentParser()
p.add_argument('--baseline', required=True)
p.add_argument('--result', required=True)
a = p.parse_args()
repo = pathlib.Path(__file__).resolve().parents[3]
red_dir, green_dir = pathlib.Path(a.baseline), pathlib.Path(a.result)
red, green = [json.loads((d / 'report.json').read_text(encoding='utf-8')) for d in (red_dir, green_dir)]
expected = {f'L{i}_{w}x{h}_w{world}_q{q}' for i in range(1, 6)
            for w, h in [(960,720),(1280,720),(1920,1080)] for world in range(2) for q in range(4)}
assert len(green['rows']) == len(expected) == 120
assert {r['name'] for r in green['rows']} == expected
assert not green['failures'], green['failures']
assert any('L3_1920x1080_w0_q0 actor clears HUD' == f for f in red['failures'])
assert green['renderer'] in ['gl_compatibility', 'forward_plus']
assert len(list(green_dir.glob('*.png'))) == 120
old = {r['name']: r for r in red['rows']}
# Screen size of the same geometry is inversely proportional to orthographic size.
scales = {r['name']: old[r['name']]['camera_size']/r['camera_size'] for r in green['rows']}
# Per-frame screen occupancy in framing.gd guards against excess zoom-out.
# Report relative scale without treating clipped baseline framing as correct.
paths = ['game/levels/mutsumi/batch_01/l01_3d/presenter.gd',
         'tests/beta_sprint/mv31_space009/framing.gd']
hashes = {}
for path in paths:
    current = hashlib.sha256((repo/path).read_bytes()).hexdigest()
    captured = hashlib.sha256((green_dir/'project'/path).read_bytes()).hexdigest()
    assert current == captured, path
    hashes[path] = current
summary = {'matrix_cases':120, 'checks':green['checks'], 'failures':0,
           'baseline_failures':len(red['failures']), 'renderer':green['renderer'],
           'min_linear_scale_relative_to_baseline':min(scales.values()),
           'max_linear_scale_relative_to_baseline':max(scales.values()),
           'L03_1920_q0_linear_scale':scales['L3_1920x1080_w0_q0'],
           'source_sha256':hashes, 'human_qa':'NOT_RUN'}
(green_dir/'comparison.json').write_text(json.dumps(summary,indent=2),encoding='utf-8')
print(json.dumps(summary,indent=2))
