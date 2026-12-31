from pathlib import Path
import sys, json
import numpy as np
d,base,final = map(Path,sys.argv[1:])
def shader(root):
    return json.loads((root/'receipt.json').read_text())['shader_sha256']
assert shader(base)==(d/'baseline.sha256').read_text() and shader(d)==shader(final)
for method in ['forward_plus','gl_compatibility']:
    log=(d/method/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
    for mode in [0,1]:
        times=[float(line.split()[2]) for line in log.splitlines() if line.startswith('GPU '+str(mode)+' ')]
        assert len(times)==80
        print(method,mode,np.percentile(times,[50,90]),np.median(np.array(times).reshape(4,20),axis=1))
