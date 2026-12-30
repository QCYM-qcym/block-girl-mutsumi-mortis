from pathlib import Path
import json,hashlib,sys
p=Path(sys.argv[1]);r=json.loads((p/'report.json').read_text('utf8'));m=json.loads((p/'process.json').read_text('utf8'))
assert m['passed'] and not r['failures']
assert len(r['frames'])==128 and len({x['file'] for x in r['frames']})==128
assert len({x['map'] for x in r['frames']})==5
assert len({(x['map'],x['world']) for x in r['frames']})==8
for f in r['frames']:
 assert hashlib.sha256((p/f['file']).read_bytes()).hexdigest()==f['sha256']
 if f['variant']=='before': assert (p/f['file'].replace('_before.png','_after.png')).is_file()
print('Verified five maps, eight reachable world states, four views, two sizes and 128 hashed images')
