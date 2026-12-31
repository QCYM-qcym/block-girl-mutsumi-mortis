from pathlib import Path
import json,html,sys
p=Path(sys.argv[1]);r=json.loads((p/'report.json').read_text('utf8'))
parts=['<!doctype html><meta charset="utf-8"><title>MV73 diagnostic ablations</title><style>body{background:#18242d;color:#e6eeeb;font:16px sans-serif;margin:24px}section{margin:32px 0}.pair{display:flex;gap:12px}figure{margin:0;width:49%}img{width:100%}figcaption{padding:8px}</style><h1>MV73 / S03・S05 展示层局部候选</h1><p>基线 690ba6c6；960×720；'+html.escape(r['renderer'])+'。原始稳定终态图，测量结束后捕获；诊断候选不是美术方案。</p>']
for row in r['rows']:
 if row['repeat']!=0 or row['variant']=='baseline':continue
 parts.append('<section><h2>'+html.escape(row['map']+' / candidate '+row['variant'])+'</h2><div class="pair">')
 for file,label in [(row['map']+'_baseline_final.png','完整展示'),(row['screenshot'],'候选 '+row['variant'])]:
  parts.append('<figure><img src="'+html.escape(file)+'"><figcaption>'+html.escape(label)+'</figcaption></figure>')
 parts.append('</div></section>')
(p/'gallery.html').write_text('\n'.join(parts),encoding='utf8')
print('6 candidate comparisons written')
