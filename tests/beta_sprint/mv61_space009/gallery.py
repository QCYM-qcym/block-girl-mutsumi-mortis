"""Build a local before/after gallery from unmodified GPU captures."""
from pathlib import Path
import json,sys,html
p=Path(sys.argv[1]);r=json.loads((p/'report.json').read_text('utf8'))
rows=['<!doctype html><meta charset="utf-8"><title>MV61 road finish</title><style>body{background:#26393b;color:#e6eeee;font:16px sans-serif;margin:24px}.pair{display:flex;gap:12px}figure{margin:0;width:50%}img{width:100%}h2{margin-top:32px}</style><h1>MV61 · Road finish · Baseline / revised</h1>']
for f in r['frames']:
 if f['variant']!='before':continue
 rows.append('<h2>'+html.escape(f['file'].replace('_before.png',''))+'</h2><div class="pair">')
 for v in ['before','after']:
  name=f['file'].replace('_before.png','_'+v+'.png')
  rows.append('<figure><figcaption>'+v+'</figcaption><img src="'+html.escape(name)+'"></figure>')
 rows.append('</div>')
(p/'gallery.html').write_text('\n'.join(rows),encoding='utf8')
print('gallery pairs',len(r['frames'])//2)
