"""Summarize the instance-only HUD simulation; never changes source or evidence images."""
import html
import json
from pathlib import Path
import sys


def main(folder):
    report = json.loads((folder / 'report.json').read_text(encoding='utf8'))
    grouped = {}
    for row in report['layouts']:
        grouped.setdefault(row['level'], []).append(row)
    summary = {}
    sections = ['<!doctype html><meta charset="utf-8"><title>MV44 HUD append simulation</title>',
                '<style>body{background:#152329;color:#edf3ef;font:16px sans-serif;margin:24px} '
                '.pair{display:flex;gap:12px}figure{margin:0;width:50%}img{width:100%} '
                'h2{margin-top:48px}p{max-width:1000px;line-height:1.6}</style>',
                '<h1>MV44 — test-instance append simulation only</h1>',
                '<p>Left: original HUD. Right: one additional candidate line on the native Label. '
                'Original hints and controls remain visible. Native camera fitting is active. '
                'This is not production integration acceptance. Projection AABBs are conservative '
                'risk indicators, not pixel occlusion masks.</p>']
    for level, rows in grouped.items():
        originals = [r['original'] for r in rows]
        mocks = [r['append_simulation'] for r in rows]
        summary[level] = {
            'samples': len(rows), 'extra': rows[0]['extra'],
            'original_line_range': [min(x['line_count'] for x in originals), max(x['line_count'] for x in originals)],
            'appended_line_range': [min(x['line_count'] for x in mocks), max(x['line_count'] for x in mocks)],
            'added_height_range': [min(b['cue'][3]-a['cue'][3] for a,b in zip(originals,mocks)), max(b['cue'][3]-a['cue'][3] for a,b in zip(originals,mocks))],
            'all_text_and_viewport_fit': all(x['text_fits'] and x['viewport_fits'] for x in mocks),
            'footer_or_header_overlap_samples': sum(x['footer_overlap'] or x['header_overlap'] for x in mocks),
            'support_risk_samples_original': sum(bool(x['support_aabb_risks']) for x in originals),
            'support_risk_samples_appended': sum(bool(x['support_aabb_risks']) for x in mocks),
            'actor_risk_samples_appended': sum(x['actor_aabb_risk'] for x in mocks),
            'minimum_footer_gap': min(x['footer_gap'] for x in mocks),
            'minimum_actor_height': min(x['actor'][3] for x in mocks),
            'minimum_support_vertical_gap': min(x['minimum_support_vertical_gap'] for x in mocks),
            'render_scale_ratio_range': [min(a['camera_size']/b['camera_size'] for a,b in zip(originals,mocks)), max(a['camera_size']/b['camera_size'] for a,b in zip(originals,mocks))],
        }
        for row in rows:
            sections.append('<h2>' + html.escape(f"{level} {row['trigger']} {row['size']} · {row['extra']}") + '</h2><div class="pair">')
            for key, caption in [('original','Original'),('append_simulation','APPEND SIMULATION')]:
                value = row[key]
                sections.append(f'<figure><figcaption>{caption}: {value["line_count"]} lines; camera size {value["camera_size"]:.3f}</figcaption><img src="{html.escape(value["frame"]["file"])}"></figure>')
            sections.append('</div>')
    (folder/'summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    (folder/'gallery.html').write_text('\n'.join(sections),encoding='utf8')
    print(json.dumps(summary,ensure_ascii=False,indent=2))


if __name__ == '__main__':
    main(Path(sys.argv[1]))
