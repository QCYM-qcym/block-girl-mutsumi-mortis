from pathlib import Path
import sys,json,hashlib,ast
root=Path(__file__).resolve().parents[3]
summary=[]
for arg in sys.argv[1:]:
 p=Path(arg);meta=json.loads((p/'process.json').read_text('utf8'));r=json.loads((p/'report.json').read_text('utf8'))
 assert meta['passed'] and not r['failures'] and len(r['frames'])==128
 assert len({f['file'] for f in r['frames']})==128
 assert len({(f['map'],f['world']) for f in r['frames']})==8
 for f in r['frames']:assert hashlib.sha256((p/f['file']).read_bytes()).hexdigest()==f['sha256']
 for n,h in json.loads((p/'sources.json').read_text('utf8')).items():assert hashlib.sha256((root/n).read_bytes()).hexdigest()==h,n
 target={f['variant']:f['top_probes'] for f in r['frames'] if f['map']=='rubik_spatial_puzzle_01' and f['q']==1 and f['world']==0 and f['size']==[960,720]}
 assert len(target['before'])==6 and len(target['after'])==6
 delta=max(abs(a-b) for x,y in zip(target['before'],target['after']) for a,b in zip(x['rgb'],y['rgb']))
 assert delta<=1/255+1e-6,delta
 summary.append(dict(evidence=p.as_posix(),process=meta,world_states=sorted({(f['map'],f['world']) for f in r['frames']}),target_top_max_byte_delta=delta*255,human_qa='NOT_RUN'))
 print(meta['renderer'],meta['checks'],'checks;',len(r['frames']),'frames; top max byte delta',delta*255)
s=Path(root/'game/levels/mutsumi/spatial_chapter/visuals/path_finish.gdshader').read_text('utf8')
b=Path(__file__).with_name('baseline.gdshader').read_text('utf8')
assert s.split('    // Quiet dressed-stone')[0]==b.split('    ALBEDO =')[0]
assert s.split('    ALBEDO =')[1]==b.split('    ALBEDO =')[1]
for f in Path(__file__).parent.glob('*.py'):ast.parse(f.read_text('utf8'))
Path(__file__).with_name('RESULTS.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
