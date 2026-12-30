"""Diagnostic wrappers only in a fresh evidence project, never the source worktree."""
from pathlib import Path
import re, hashlib, json
VIS='game/levels/mutsumi/spatial_chapter/visuals/'
TARGETS={
 VIS+'path_finish.gd': {'_refresh':'path','bind':None},
 VIS+'numbered_actor.gd': {'bind':'actor','_sync':None},
 VIS+'marker_layout.gd': {'layout_markers':'marker','bind':None},
 VIS+'world_atmosphere.gd': {'bind':'atmosphere','_ensure_plane':None,'_sync_plane':None,'_on_committed':None},
 VIS+'mechanism_accents.gd': {'bind':'accents','_rebuild':None,'_symbol':None,'_finish_supports':None},
 VIS+'chapter_framing.gd': {'fit_board':None},
 'experiments/spatial_puzzle_batch_01/host/spatial_lab.gd': {'_build_geometry':None,'_build_action_markers':None,'_finish_shift':None,'_on_committed':None},
 'experiments/game_feel_01/host/core_lab.gd': {'_build_geometry':None},
 'game/levels/mutsumi/spatial_chapter/spatial_level.gd': {'_on_committed':None},
}
def patch(project: Path):
 records=[]
 for name,methods in TARGETS.items():
  p=project/name;original=p.read_bytes();s=original.decode('utf8');wrappers=[]
  for method,disable in methods.items():
   pattern=r'^func '+re.escape(method)+r'\(([^\n]*)\)\s*->\s*void:\s*$'
   hits=list(re.finditer(pattern,s,re.M));assert len(hits)==1,(name,method)
   m=hits[0];signature=m.group(0).strip();args=m.group(1)
   names=[x.strip().split(':')[0].split('=')[0].strip() for x in args.split(',') if x.strip()]
   impl='_mv74_'+Path(name).stem+'_'+method
   s=s[:m.start()]+signature.replace('func '+method+'(', 'func '+impl+'(')+s[m.end():]
   tag=Path(name).stem+'.'+method
   body=signature+'\n'
   if disable: body+='\tif _MV74.disabled("'+disable+'"): return\n'
   body+='\tvar mv74_start := Time.get_ticks_usec()\n\t'+impl+'('+','.join(names)+')\n'
   body+='\t_MV74.record("'+tag+'", mv74_start)\n'
   wrappers.append(body)
  s+='\nconst _MV74 = preload("res://tests/beta_sprint/mv74_space009/meter.gd")\n'+'\n'.join(wrappers)
  if name.endswith('mechanism_accents.gd'):
   needle='\t\tvar image := Image.new()'
   assert s.count(needle)==1
   s=s.replace(needle,'\t\t_MV74.record("accents.svg_cache_miss", Time.get_ticks_usec())\n'+needle)
  if name.endswith('path_finish.gd'):
   s=s.replace('\t\tvar pass_material := ShaderMaterial.new()', '\t\t_MV74.record("path.new_pass", Time.get_ticks_usec())\n\t\tvar pass_material := ShaderMaterial.new()')
  owner = '_runtime' if name.endswith('mechanism_accents.gd') else 'runtime'
  s=s.replace('Geometry.snapshot(', '_MV74.geometry('+owner+',')
  s=s.replace('_MV74','_MV74_'+Path(name).stem)
  p.write_text(s,encoding='utf8',newline='\n')
  records.append({'file':name,'original_sha256':hashlib.sha256(original).hexdigest(),'instrumented_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'methods':methods})
 return records
