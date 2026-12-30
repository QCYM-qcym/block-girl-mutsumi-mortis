from pathlib import Path
from statistics import median,pstdev,mean
from collections import defaultdict
import json,sys
all_results=[]
for arg in sys.argv[1:]:
 p=Path(arg);r=json.loads((p/'report.json').read_text('utf8'));result={'evidence':str(p),'renderer':r['renderer'],'maps':[]}
 for map_id in ['face_lock_lab','rubik_spatial_puzzle_01']:
  rows=[x for x in r['rows'] if x['map']==map_id];pairs=[];parts=defaultdict(list)
  for repeat in range(6):
   pair={x['variant']:x for x in rows if x['repeat']==repeat};times={}
   assert pair['baseline']['state_before']==pair['geometry']['state_before'] and pair['baseline']['state_after']==pair['geometry']['state_after']
   for variant,row in pair.items():
    commit=row['commit_frame'];events=[e for e in row['events'] if e[0]==commit]
    times[variant]=sum(e[2] for e in events if e[1]=='spatial_lab._finish_shift')/1000
    totals=defaultdict(float);counts=defaultdict(int)
    for _,tag,us in events:totals[tag]+=us/1000;counts[tag]+=1
    for tag,ms in totals.items():parts[variant+'/'+tag].append(ms)
    if variant=='geometry':
     assert counts['reader.hit_total']==5 and counts['reader.current_compute']==1
     projected=[e for e in row['events'] if e[1]=='reader.projected_compute']
     parts['geometry/projected_window_compute'].append(sum(e[2] for e in projected)/1000)
     parts['geometry/projected_window_count'].append(len(projected))
     parts['geometry/project_pose_precommit'].append(sum(e[2] for e in row['events'] if e[1]=='project_pose.total' and e[0]<commit)/1000)
     assert all(e[0]<commit for e in projected)
   pairs.append({'repeat':repeat,'baseline_ms':times['baseline'],'wired_ms':times['geometry'],'ratio':times['geometry']/times['baseline']})
  ratios=[x['ratio'] for x in pairs]
  item={'map':map_id,'pairs':pairs,'ratio_median':median(ratios),'ratio_min':min(ratios),'ratio_max':max(ratios),'ratio_cv':pstdev(ratios)/mean(ratios),'wired_faster_pairs':sum(v<1 for v in ratios),'cpu_commit_ms':{k:{'median':median(v),'samples':v} for k,v in sorted(parts.items())}}
  result['maps'].append(item)
  print(r['renderer'],map_id,'paired ratio median/min/max',round(median(ratios),3),round(min(ratios),3),round(max(ratios),3),'faster pairs',item['wired_faster_pairs'])
  for key in ['reader.inputs','reader.keys','reader.hit_copy','reader.store_copies','reader.validation_and_store','reader.current_compute','reader.hit_total','reader.miss_total','projected_window_compute','projected_window_count']:
   print(key,item['cpu_commit_ms'].get('geometry/'+key,{}).get('median'))
 all_results.append(result)
Path(__file__).with_name('RATIOS.json').write_text(json.dumps(all_results,indent=2)+'\n',encoding='utf8')
