"""Check the unchanged MV73 campaign criteria and the fixed-depth PCM lab."""
import json
from pathlib import Path
import sys
import importlib.util
import numpy as np

spec = importlib.util.spec_from_file_location("meter73",Path(__file__).resolve().parents[1]/"mv73_audio11/analyze.py")
meter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(meter)


def lab(folder):
    def get(name):
        return json.loads((folder/(name+".json")).read_text(encoding="utf8"))
    run,meta = get("process"),get("meter")
    assert run["mode"]=="lab" and not run["code"] and not run["diagnostics"]
    assert "LAB_PASS" in (folder/"run.log").read_text(encoding="utf8",errors="replace")
    assert meta["rate"]==44100
    raw = np.fromfile(folder/"SFX.f32","<f4").reshape(-1,2)
    fx = raw*10**(meta["gains"]["SFX"]/20)
    data = []
    for p,key,label in meta["marks"]:
        if key!="disconnect":
            continue
        q, = [a for a,b,c in meta["marks"] if b=="shift" and c==label]
        assert p-q==int(label.split("_")[0])*4096
        i = p+66
        cue = meter.disc[:meter.n,None]
        residual = fx[i:i+meter.n]-cue
        x = meter.shift[p-q:p-q+meter.n]
        attenuation = meter.db(((residual[:,0]@x)/(x@x))**2)
        ratio = meter.db(meter.power(cue,meter.center)/meter.power(residual,meter.center))
        tail = meter.shift[p-q+23000:p-q+28000]
        restored = meter.db(((fx[i+23000:i+28000,0]@tail)/(tail@tail))**2)
        assert abs(restored)<0.05 and ratio>0 and attenuation<-3
        data.append(dict(label=label,octave=ratio,attenuation=attenuation,recovered=restored))
    assert len(data)==3
    return dict(folder=folder.name,rows=data,status="LAB_PASS")


if __name__=="__main__":
    full,isolated = map(Path,sys.argv[1:])
    result = meter.analyze(full)
    assert result["run"]["mode"]=="duck"
    assert result["base"]==(isolated/"director.sha256").read_text()
    print(json.dumps(dict(campaign=result,lab=lab(isolated)),indent=2))
