"""Aggregate inclusive instrument timings; do not add nested method totals."""
from pathlib import Path
from statistics import median
from collections import defaultdict
import json,sys,hashlib
ROOT=Path(__file__).resolve().parents[3]
def stats(values):
 return {'median':median(values),'min':min(values),'max':max(values)} if values else None
all_results=[]
for arg in sys.argv[1:]:
 p=Path(arg);r=json.loads((p/'report.json').read_text('utf8'));meta=json.loads((p/'process.json').read_text('utf8'))
 assert meta['passed'] and not r['failures'] and len(r['rows']) in [6,36]
 for n,h in json.loads((p/'sources.json').read_text('utf8')).items(): assert hashlib.sha256((ROOT/n).read_bytes()).hexdigest()==h,n
 for n,h in json.loads((p/'screenshots.json').read_text('utf8')).items(): assert hashlib.sha256((p/n).read_bytes()).hexdigest()==h,n
 for record in json.loads((p/'patches.json').read_text('utf8')):
  assert hashlib.sha256((p/'project'/record['file']).read_bytes()).hexdigest()==record['instrumented_sha256'],record['file']
 groups=defaultdict(list);expected={}
 for row in r['rows']:
  identity=(row['state_before'],row['state_after'])
  if row['map'] not in expected:expected[row['map']]=identity
  assert identity==expected[row['map']],(row['map'],row['variant'],'state mismatch')
  c=row['commit_frame'];terminal=[e for e in row['events'] if e[0]==c]
  window=[f for f in row['frames'] if c-2<=f['frame']<=c+3]
  steady=[f for f in row['frames'] if f['frame']>c+15]
  methods=defaultdict(list)
  for _,tag,us in terminal:methods[tag].append(us/1000)
  init_counts=defaultdict(int)
  for _,tag,_ in row['initialization']:init_counts[tag]+=1
  groups[row['map'],row['variant']].append(dict(repeat=row['repeat'],
   methods={k:{'calls':len(v),'total_ms':sum(v)} for k,v in methods.items()},
   initialization_counts=dict(init_counts),terminal_frame=c,
   terminal_window_wall_max_ms=max(f['wall_ms'] for f in window),
   terminal_window_render_cpu_max_ms=max(f['render_cpu_ms'] for f in window),
   terminal_window_render_gpu_max_ms=max(f['render_gpu_ms'] for f in window),
   steady_gpu_ms=median(f['render_gpu_ms'] for f in steady),
   steady_draw_calls=median(f['draw_calls'] for f in steady),
   steady_resources=median(f['resources'] for f in steady),
   steady_wall_ms=median(f['wall_ms'] for f in steady),
   new_block_count=len(set(row['after']['blocks'])-set(row['before']['blocks'])),
   prior_block_count=len(row['before']['blocks']),
   skin_id_preserved=row['before']['skin']==row['after']['skin'],
   backdrop_id_preserved=row['before']['atmosphere']==row['after']['atmosphere']))
 output={'evidence':p.as_posix(),'renderer':r['renderer'],'gpu':r['gpu'],'process':meta,'groups':[]}
 for (map_id,variant),trials in groups.items():
  keys=set().union(*(x['methods'].keys() for x in trials))
  item={'map':map_id,'variant':variant,'trials':trials,'method_ms':{k:stats([x['methods'].get(k,{}).get('total_ms',0) for x in trials]) for k in sorted(keys)}}
  for key in ['terminal_window_wall_max_ms','terminal_window_render_cpu_max_ms','terminal_window_render_gpu_max_ms','steady_gpu_ms','steady_draw_calls','steady_resources','steady_wall_ms']:
   item[key]=stats([x[key] for x in trials])
  output['groups'].append(item)
  finish=item['method_ms'].get('spatial_lab._finish_shift',{}).get('median',0)
  print(r['renderer'],map_id,variant,'finish_ms',round(finish,3),'window_wall',round(item['terminal_window_wall_max_ms']['median'],3),'gpu',round(item['steady_gpu_ms']['median'],3),'draws',item['steady_draw_calls']['median'])
 (p/'analysis.json').write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
 all_results.append(output)
Path(__file__).with_name('RESULTS.json').write_text(json.dumps(all_results,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
