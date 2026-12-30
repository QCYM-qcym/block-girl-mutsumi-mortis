import json,sys
from pathlib import Path
import numpy as np


def analyze(folder):
    report = json.loads((folder/'report.json').read_bytes())
    rows = report['rows']
    frames = np.memmap(folder/'frames.rgb', np.uint8, 'r').reshape(-1,144,224,3)
    if len(rows) != len(frames) or report['failures']:
        raise ValueError(folder)
    print(folder.name, len(rows))
    layer = np.array([r['layer'] for r in rows])
    changed = np.diff(layer) != 0
    if list(np.diff(layer)[changed]) != [1,-1]:
        raise ValueError("Expected exactly two switches")
    for key in ['lean','yaw','phase','y']:
        delta = np.diff([r[key] for r in rows])
        print(key,'switch deltas', delta[changed], 'peak same-world', abs(delta[~changed]).max())
    for label, roi in [('face',frames[:,47:95,106:184]), ('sky',frames[:,1:14,45:110])]:
        diff = np.abs(np.diff(roi.astype(np.int16),axis=0)).mean(axis=(1,2,3))
        peak = np.argmax(np.where(changed,-1,diff))+1
        print(label,'mean absolute RGB change at switches',diff[changed],
              'max same-world', diff[peak-1],rows[peak]['tag'],rows[peak]['i'])
        if folder.name == 'reduced' and diff[~changed].max()>0:
            print('check reduced residual', np.count_nonzero(diff[~changed]))
    for j in np.flatnonzero(changed):
        print(rows[j]['tag'],rows[j]['i'],'->',rows[j+1]['i'])
    for tag in ('lean','tilt','turn'):
        active = [i for i,r in enumerate(rows) if r['tag']==tag and r['gesture']>0.01]
        if active:
            print(tag,'active',len(active),'duplicate face pairs',sum(
                np.array_equal(frames[i,47:95,106:184],frames[i-1,47:95,106:184]) for i in active))


if __name__ == '__main__':
    for stage in ('standard','reduced','wide'):
        analyze(Path(sys.argv[1])/stage)
