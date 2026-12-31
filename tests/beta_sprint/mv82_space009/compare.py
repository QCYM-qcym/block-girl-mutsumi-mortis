"""Require same source, harness, frame number and full pose before pixel comparison."""
from pathlib import Path
import hashlib
import html
import json
import sys

current, removed = (Path(p).resolve() for p in sys.argv[1:3])
def read(folder, name): return json.loads((folder / name).read_text('utf8'))
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
cm, rm = (read(p, 'process.json') for p in [current, removed])
cr, rr = (read(p, 'report.json') for p in [current, removed])
assert cm['passed'] and rm['passed']
assert cm['variant'] == 'current' and rm['variant'] == 'removed'
for key in ['base', 'source_commit', 'renderer', 'map', 'script_sha256', 'original_spatial_level_sha256', 'engine_sha256', 'fixed_fps']:
    assert cm[key] == rm[key], ('provenance mismatch', key)
assert cm['patched_paths'] == []
assert rm['patched_paths'] == ['game/levels/mutsumi/spatial_chapter/spatial_level.gd']
assert cm['effective_spatial_level_sha256'] == cm['original_spatial_level_sha256']
assert rm['effective_spatial_level_sha256'] != rm['original_spatial_level_sha256']
assert cm['proof'] == rm['proof'], 'Menu or actual L05 proof image changed between variants'
for folder, meta, report in [(current, cm, cr), (removed, rm, rr)]:
    assert not meta['source_drift'] and not meta['diagnostics'] and not report['failures']
    for f in report['frames']: assert sha(folder / f['file']) == f['sha256']
    for name, digest in meta['proof'].items(): assert sha(folder / name) == digest
    assert all(not item['shared_environment'] for item in report['lifecycle'])
    assert all(item['camera_environment'] == (meta['variant'] == 'current') for item in report['lifecycle'])
    assert all(item['shell_state'] == 3 for item in report['lifecycle']), 'Expected actual Shell PLAYING state'
    steps = {item['stage']: item for item in report['lifecycle']}
    assert steps['cold']['camera_id'] == steps['reset']['camera_id']
    assert len({steps[k]['camera_id'] for k in ['cold', 'reenter', 'after_l05']}) == 3
    assert steps['reset']['scope']['generation'] > steps['cold']['scope']['generation']
cf, rf = ({f['file']: f for f in r['frames']} for r in [cr, rr])
assert cf.keys() == rf.keys()
phases = ['spawn', 'inner'] if cm['map'] == 'rubik_spatial_puzzle_01' else ['spawn']
expected = {f'{case}_{phase}_w{int(phase == "inner")}_q{q}.png'
            for case in ['cold', 'reset', 'reenter', 'after_l05'] for phase in phases for q in range(4)}
assert set(cf) == expected
pairs, identical = [], 0
for name, a in cf.items():
    b = rf[name]
    assert a['pose'] == b['pose'], ('unmatched pose', name)
    assert a['frame'] == b['frame'], ('unmatched simulation frame', name, a['frame'], b['frame'])
    assert a['camera_environment'] and not b['camera_environment']
    same = a['sha256'] == b['sha256']
    identical += int(same)
    pairs.append({'file': name, 'same_pose': True, 'same_frame': a['frame'], 'identical_png': same,
                  'current_dark_pixels': a.get('dark_pixels'), 'removed_dark_pixels': b.get('dark_pixels')})
if cm['renderer'] == 'forward_plus':
    assert identical == len(cf), 'Forward+ changed with camera-scoped default Environment'
stable = 0
for phase in phases:
    for q in range(4):
        key = f'{phase}_w{int(phase == "inner")}_q{q}.png'
        base = cf['cold_' + key]
        for case in ['reset', 'reenter', 'after_l05']:
            value = cf[case + '_' + key]
            assert base['pose'] == value['pose'], ('lifecycle pose drift', case, key)
            assert base['sha256'] == value['sha256'], ('current lifecycle picture drift', case, key)
            stable += 1
summary = {'base': cm['base'], 'source_commit': cm['source_commit'], 'script_sha256': cm['script_sha256'],
           'renderer': cm['renderer'], 'map': cm['map'], 'matched_pose_and_frame_pairs': len(pairs),
           'identical_variant_pairs': identical, 'identical_current_lifecycle_pairs': stable,
           'identical_menu_and_l05_proofs': len(cm['proof']),
           'checks': cm['checks'] + rm['checks'], 'pairs': pairs, 'human_qa': 'NOT_RUN'}
(current / 'comparison.json').write_text(json.dumps(summary, indent=2), encoding='utf8')
rows = []
for item in pairs:
    name = html.escape(item['file'], quote=True)
    alternate = html.escape('../' + removed.name + '/' + item['file'], quote=True)
    rows.append(f'<section><h2>{name} / frame {item["same_frame"]}</h2><div><figure><figcaption>Current camera Environment</figcaption><a href="{name}"><img loading="lazy" src="{name}"></a></figure><figure><figcaption>Removed in isolated copy</figcaption><a href="{alternate}"><img loading="lazy" src="{alternate}"></a></figure></div></section>')
page = '<!doctype html><meta charset="utf-8"><title>MV82 matched environment comparison</title><style>body{background:#18282d;color:#edf2ef;font:15px sans-serif;margin:24px}section>div{display:flex}figure{flex:1;margin:8px}img{width:100%}h2{font-size:18px}</style>'
page += '<h1>MV82 / ' + html.escape(cm['renderer'] + ' / ' + cm['map']) + '</h1><p>Same source base, harness SHA, simulation frame, pose and frozen backdrop. Original native PNGs. No comparison with MV79 or MV80 screenshots.</p>'
(current / 'comparison.html').write_text(page + ''.join(rows), encoding='utf8')
print(json.dumps({k: v for k, v in summary.items() if k != 'pairs'}))
