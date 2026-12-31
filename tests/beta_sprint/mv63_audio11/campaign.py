"""Check natural Shell results against the isolated candidate measurement."""
from pathlib import Path
import json
import sys
import numpy as np

folder, comparison = map(Path,sys.argv[1:3])
if len(sys.argv)>3:
    sys.path.insert(0,sys.argv[3])
import pyloudnorm as pyln

ref = json.loads((comparison/"comparison.json").read_text())
assert (folder/"director.sha256").read_text() in ref["source"].values()
process = json.loads((folder/"process.json").read_text())
assert process["finished"] and process["goals"]==10 and not any(
    process[key] for key in ("code","diagnostics","findings","failures"))
data = json.loads((folder/"meter.json").read_text())
assert data["gains"] == {"Master":0,"SFX":-6,"Ambience":-12}
rate = int(data["rate"])
meter = pyln.Meter(rate)
goals = [(f,id_) for f,key,id_,*_ in data["marks"] if key=="goal"]
assert len(goals)==len(set(k for f,k in goals))==10
assert sum(m[1]=="music:complete" for m in data["marks"])==10
levels = {}
for bus, gain in data["gains"].items():
    signal = np.fromfile(folder/(bus+".f32"),"<f4").reshape(-1,2)*np.float32(10**(gain/20))
    if bus=="Master":
        peak = float(abs(signal).max())
        assert 0<peak<1
    for frame,level in goals:
        clip = signal[frame+int(.4*rate):frame+int(1.9*rate)]
        value = float(meter.integrated_loudness(clip))
        levels.setdefault(level,{})[bus] = round(value,2)
        assert abs(value-ref["candidate"][bus]["early_lufs"])<0.5,(level,bus,value)
print(json.dumps(dict(process=process, peak_dbfs=round(float(20*np.log10(peak)),2),
                      early_lufs=levels),indent=2))
