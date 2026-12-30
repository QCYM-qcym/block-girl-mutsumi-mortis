from pathlib import Path
import json,sys
from statistics import median
from PIL import Image,ImageChops
summary=[]
for arg in sys.argv[1:]:
 p=Path(arg);r=json.loads((p/'report.json').read_text('utf8'));groups=[];pictures=[]
 for map_id in ['face_lock_lab','rubik_spatial_puzzle_01']:
  baseline=Image.open(p/(map_id+'_baseline_final.png')).convert('RGB')
  for variant in ['baseline','geometry','prewarm','combined']:
   rows=[x for x in r['rows'] if x['map']==map_id and x['variant']==variant]
   assert len(rows)==3
   times=[];misses=[];hits=[];svg=[];builds=[]
   for row in rows:
    es=[e for e in row['events'] if e[0]==row['commit_frame']]
    times.append(sum(e[2] for e in es if e[1]=='spatial_lab._finish_shift')/1000)
    misses.append(sum(e[1]=='geometry.miss' for e in es));hits.append(sum(e[1]=='geometry.hit' for e in es))
    svg.append(sum(e[1]=='accents.svg_cache_miss' for e in es));builds.append(sum(e[1]=='spatial_lab._build_geometry' for e in es))
   group=dict(map=map_id,variant=variant,finish_ms=times,median_ms=median(times),geometry_misses=misses,geometry_hits=hits,svg_misses=svg,builds=builds,prewarm_ms=[x['warm_us']/1000 for x in rows],cache_count=[x['before']['accents']['material_cache_count'] for x in rows])
   groups.append(group);print(group)
   if variant!='baseline':
    test=Image.open(p/(map_id+'_'+variant+'_final.png')).convert('RGB');diff=ImageChops.difference(baseline,test)
    raw=diff.tobytes();changed=sum(any(raw[i:i+3]) for i in range(0,len(raw),3));maximum=max(x[1] for x in diff.getextrema())
    picture=dict(map=map_id,variant=variant,changed_pixels=changed,max_channel_delta=maximum,total_pixels=baseline.width*baseline.height)
    pictures.append(picture);print('IMAGE',picture)
 summary.append(dict(evidence=str(p),groups=groups,pictures=pictures))
Path(__file__).with_name('COMPARISON.json').write_text(json.dumps(summary,indent=2)+'\n',encoding='utf8')
