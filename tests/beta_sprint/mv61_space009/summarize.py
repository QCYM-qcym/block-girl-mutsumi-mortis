from pathlib import Path
import json,sys,hashlib
root=Path(__file__).resolve().parents[3]
results=[]
for arg in sys.argv[1:]:
 p=Path(arg);r=json.loads((p/'report.json').read_text('utf8'));meta=json.loads((p/'process.json').read_text('utf8'))
 assert meta['passed'] and not r['failures'] and len(r['frames'])==128
 assert len({x['file'] for x in r['frames']})==128
 for f in r['frames']: assert hashlib.sha256((p/f['file']).read_bytes()).hexdigest()==f['sha256']
 for name,digest in json.loads((p/'sources.json').read_text('utf8')).items(): assert hashlib.sha256((root/name).read_bytes()).hexdigest()==digest,name
 samples=[f for f in r['frames'] if f['map']=='rubik_spatial_puzzle_01' and f['world']==0 and f['q']==1 and f['size']==[960,720]]
 target={f['variant']:f['top_probes'] for f in samples}
 after=[probe['rgb'] for probe in target['after'] if probe['cube'] in ['east','south']]
 assert len(after)==6 and all(.45<min(rgb) and max(rgb)<.9 for rgb in after),after
 item=dict(evidence=p.as_posix(),renderer=meta['renderer'],checks=r['checks'],frames=len(r['frames']),diagnostics=meta['diagnostics'],source_drift=meta['source_drift'],target_pixels=target,profile=r['profile'],human_qa='NOT_RUN')
 results.append(item)
 print(meta['renderer'], 'target after RGB byte range',min(round(c*255) for rgb in after for c in rgb),max(round(c*255) for rgb in after for c in rgb))
Path(__file__).with_name('RESULTS.json').write_text(json.dumps(results,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
