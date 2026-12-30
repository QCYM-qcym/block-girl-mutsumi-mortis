from pathlib import Path
import hashlib
from instrument import patch as base_patch
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def patch(project):
 records=base_patch(project)
 name='experiments/spatial_puzzle_batch_01/host/spatial_lab.gd';p=project/name;s=p.read_text('utf8')
 needle='\treturn _geometry_read.snapshot(runtime, state)'
 assert s.count(needle)==1
 s=s.replace(needle,'\tif _MV76_spatial_lab.variant == "baseline": return _MV76_spatial_lab.direct(runtime,state)\n'+needle)
 p.write_text(s,encoding='utf8');next(x for x in records if x['file']==name)['instrumented_sha256']=sha(p)
 name='experiments/game_feel_01/host/core_lab.gd';p=project/name;s=p.read_text('utf8')
 s=s.replace('func project_pose(pose: Dictionary) -> Dictionary:', 'func _mv76_pose(pose: Dictionary) -> Dictionary:')
 s+='\nfunc project_pose(pose: Dictionary) -> Dictionary:\n\tvar start := Time.get_ticks_usec()\n\tvar result := _mv76_pose(pose)\n\t_MV76_core_lab.record("project_pose.total",start)\n\treturn result\n'
 p.write_text(s,encoding='utf8');next(x for x in records if x['file']==name)['instrumented_sha256']=sha(p)
 name='game/levels/mutsumi/spatial_chapter/visuals/presentation_geometry_read.gd';p=project/name;before=sha(p);s=p.read_text('utf8')
 s=s.replace('func snapshot(runtime: Object, state: Dictionary) -> Dictionary:', 'func _mv76_snapshot(runtime: Object, state: Dictionary) -> Dictionary:')
 s=s.replace('\tvar scope: Dictionary', '\tvar input_start := Time.get_ticks_usec()\n\tvar scope: Dictionary',1)
 s=s.replace('\tvar same_owner:', '\t_M.record("reader.inputs",input_start)\n\tvar key_start := Time.get_ticks_usec()\n\tvar same_owner:',1)
 s=s.replace('\t_runtime = weakref(runtime)', '\t_runtime = weakref(runtime)\n\t_M.record("reader.keys",key_start)')
 s=s.replace('\t\treturn _entry.result.duplicate(true)', '\t\tvar copy_start := Time.get_ticks_usec()\n\t\tvar copied: Dictionary = _entry.result.duplicate(true)\n\t\t_M.record("reader.hit_copy",copy_start)\n\t\treturn copied')
 s=s.replace('\tvar result: Dictionary = Geometry.snapshot(level,state)', '\tvar compute_start := Time.get_ticks_usec()\n\tvar result: Dictionary = Geometry.snapshot(level,state)\n\t_M.record("reader.projected_compute" if state != current else "reader.current_compute",compute_start)\n\tvar validation_start := Time.get_ticks_usec()')
 s=s.replace('\t\t_entry = {', '\t\tvar store_start := Time.get_ticks_usec()\n\t\t_entry = {')
 s=s.replace('\treturn result', '\t\t_M.record("reader.store_copies",store_start)\n\t_M.record("reader.validation_and_store",validation_start)\n\treturn result')
 s+='\nconst _M = preload("res://tests/beta_sprint/mv76_space009/meter.gd")\nfunc snapshot(runtime: Object, state: Dictionary) -> Dictionary:\n\tvar start := Time.get_ticks_usec()\n\tvar hits := _hits\n\tvar result := _mv76_snapshot(runtime,state)\n\t_M.record("reader.hit_total" if _hits>hits else "reader.miss_total",start)\n\treturn result\n'
 p.write_text(s,encoding='utf8');records.append({'file':name,'original_sha256':before,'instrumented_sha256':sha(p),'purpose':'CPU breakdown; identical original decisions'})
 return records
