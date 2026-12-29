"""Summarize real production hint-strength switches and H transitions."""
import html
import json
from pathlib import Path
import sys


def step_percent(a,b):
    return abs(a['camera_size']/b['camera_size']-1)*100


def main(folder):
    r=json.loads((folder/'report.json').read_text('utf8'))
    groups={}
    for row in r['layouts']: groups.setdefault(row['level'],[]).append(row)
    summary={}
    page=['<!doctype html><meta charset="utf-8"><title>MV45 real hint settings</title>',
        '<style>body{background:#152329;color:#edf3ef;font:16px sans-serif;margin:24px}.pair{display:flex;gap:12px}figure{margin:0;width:50%}img{width:100%}h2{margin-top:48px}p{line-height:1.6}</style>',
        '<h1>MV45 — real production HUD / real settings</h1>',
        '<p>Left: context strength 1; right: enhanced strength 2. Real settings slider, apply and resume. No HUD text mutation. H tests below each 900×700 spatial pair. Native camera is active. Projection bounds indicate overlap risk, not pixel-depth masks.</p>']
    for tag,rows in groups.items():
        enhanced=[x['enhanced'] for x in rows]
        cycles=[c for x in rows for c in x['h_cycles']]
        first_h=[x['first_h'] for x in rows if x.get('first_h')]
        trace=[t for t in r['transitions'] if t['level']==tag]
        jumps=[]
        for t in trace:
            pairs=list(zip(t['samples'],t['samples'][1:]))
            jumps.append({'context':t['context'],'kind':t['kind'],'target':t['target'],'size':t['size'],
                'max_step_scene_scale_change_percent':max((step_percent(a,b) for a,b in pairs),default=0),
                'max_visible_step_scene_scale_change_percent':max((step_percent(a,b) for a,b in pairs if a['hud_visible'] and b['hud_visible']),default=0),
                'first_last_scene_scale_change_percent':step_percent(t['samples'][0],t['samples'][-1]),
                'visible_actor_risk_frames':sum(x['hud_visible'] and x['alpha']>0 and x['actor_aabb_risk'] for x in t['samples']),
                'visible_support_risk_frames':sum(x['hud_visible'] and x['alpha']>0 and x['support_risks']>0 for x in t['samples'])})
        summary[tag]={'samples':len(rows),'extra':rows[0]['extra'],
            'line_count_range':[min(x['line_count'] for x in enhanced),max(x['line_count'] for x in enhanced)],
            'all_text_and_viewport_fit':all(x['text_fits'] and x['viewport_fits'] for x in enhanced),
            'footer_header_overlap_samples':sum(x['footer_overlap'] or x['header_overlap'] for x in enhanced),
            'actor_risk_samples':sum(x['actor_aabb_risk'] for x in enhanced),
            'support_risk_samples':sum(bool(x['support_aabb_risks']) for x in enhanced),
            'minimum_actor_height':min(x['actor'][3] for x in enhanced),
            'minimum_support_gap':min(x['minimum_support_vertical_gap'] for x in enhanced),
            'max_scene_scale_reduction_percent':max((1-x['original']['camera_size']/x['enhanced']['camera_size'])*100 for x in rows),
            'max_revert_residual_scale_difference_percent':max(step_percent(x['original'],x['reverted']) for x in rows),
            'h_cycles':len(cycles),
            'first_h_samples':len(first_h),
            'first_h_max_scene_scale_change_percent':max((step_percent(c['hidden'],c['shown']) for c in first_h),default=0),
            'h_max_hide_scale_change_percent':max((step_percent(c['shown'],c['hidden']) for c in cycles),default=0),
            'h_max_restore_scale_change_percent':max((step_percent(c['shown'],c['restored']) for c in cycles),default=0),
            'transitions':jumps}
        for row in rows:
            page.append('<h2>'+html.escape(f"{tag} {row['trigger']} {row['size']} · {row['extra']}")+'</h2><div class="pair">')
            for key,title in [('original','Context 1'),('enhanced','Enhanced 2')]:
                v=row[key]
                page.append(f'<figure><figcaption>{title}: {v["line_count"]} lines; camera {v["camera_size"]:.3f}</figcaption><img src="{html.escape(v["frame"]["file"])}"></figure>')
            page.append('</div>')
            if row.get('first_h'):
                page.append('<h3>First H after selecting enhanced while hidden</h3><div class="pair">')
                for v in [row['first_h']['hidden'],row['enhanced']]:
                    page.append(f'<figure><figcaption>camera {v["camera_size"]:.3f}</figcaption><img src="{html.escape(v["frame"]["file"])}"></figure>')
                page.append('</div>')
            for c in row['h_cycles']:
                page.append(f'<h3>H cycle, strength {c["strength"]}</h3><div class="pair">')
                for key in ['hidden','restored']:
                    v=c[key]
                    page.append(f'<figure><figcaption>{key}: camera {v["camera_size"]:.3f}</figcaption><img src="{html.escape(v["frame"]["file"])}"></figure>')
                page.append('</div>')
    (folder/'summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    (folder/'gallery.html').write_text('\n'.join(page),encoding='utf8')
    print(json.dumps({k:{a:b for a,b in v.items() if a!='transitions'} for k,v in summary.items()},ensure_ascii=False,indent=2))
    print('TRACE FRAMES',sum(len(t['samples']) for t in r['transitions']))
    print('MAX JUMPS',json.dumps(sorted([dict(level=k,**t) for k,v in summary.items() for t in v['transitions']],key=lambda x:x['max_visible_step_scene_scale_change_percent'],reverse=True)[:8],ensure_ascii=False,indent=2))


if __name__=='__main__': main(Path(sys.argv[1]))
