"""Second diagnostic pass: time display-layer query call sites, no rule edits."""
from pathlib import Path
import hashlib
import instrument
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def patch(project):
 instrument.TARGETS['game/levels/mutsumi/spatial_chapter/spatial_level.gd']['_refresh_guidance']=None
 instrument.TARGETS['experiments/spatial_puzzle_batch_01/host/spatial_lab.gd']['_update_status']=None
 instrument.TARGETS['game/levels/mutsumi/spatial_chapter/guidance/contextual_guide.gd']={}
 records=instrument.patch(project)
 for record in records:
  p=project/record['file'];s=p.read_text('utf8');edits=[]
  for expression in ['Goal.is_goal','Geometry.snapshot','GateRules.gate_rejection','FallPermission.evaluate']:
   start=0
   while True:
    at=s.find(expression+'(',start)
    if at<0:break
    begin=at+len(expression)+1;end=begin;depth=1
    while depth:
     if s[end]=='(':depth+=1
     elif s[end]==')':depth-=1
     end+=1
    args=s[begin:end-1]
    line=s.count('\n',0,at)+1
    label=Path(record['file']).stem+'.query.'+expression+'.L'+str(line)
    replace='_MV71_'+p.stem+'.measure("'+label+'", '+expression+', ['+args+'])'
    if expression=='GateRules.gate_rejection':replace='int('+replace+')'
    if expression=='FallPermission.evaluate':replace='Dictionary('+replace+')'
    edits.append((at,end,replace));start=end
  for a,b,text in sorted(edits,reverse=True):s=s[:a]+text+s[b:]
  p.write_text(s,encoding='utf8',newline='\n');record['instrumented_sha256']=digest(p);record['query_sites']=len(edits)
 p=project/'tests/beta_sprint/mv71_space009/meter.gd';before=digest(p)
 with p.open('a',encoding='utf8',newline='\n') as f:
  f.write('\nstatic func measure(tag: String, callback: Callable, args: Array) -> Variant:\n\tvar start := Time.get_ticks_usec()\n\tvar value: Variant = callback.callv(args)\n\trecord(tag,start)\n\treturn value\n')
 records.append({'file':p.relative_to(project).as_posix(),'original_sha256':before,'instrumented_sha256':digest(p),'purpose':'query timer'})
 p=project/'tests/beta_sprint/mv71_space009/probe.gd';before=digest(p)
 s=p.read_text('utf8');needle='var variants := ["baseline","path","actor","marker","atmosphere","accents"]'
 assert s.count(needle)==1;s=s.replace(needle,'var variants := ["baseline"]')
 p.write_text(s,encoding='utf8',newline='\n')
 records.append({'file':p.relative_to(project).as_posix(),'original_sha256':before,'instrumented_sha256':digest(p),'purpose':'baseline-only attribution'})
 return records
