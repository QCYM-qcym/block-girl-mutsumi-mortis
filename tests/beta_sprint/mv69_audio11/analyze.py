"""Summarize mv62 bus captures at Shell transitions without writing to evidence."""
import json
import re
from pathlib import Path
import sys
import numpy as np


def analyze(folder):
    def read(name):
        return json.loads((folder / name).read_text(encoding="utf8"))

    meta = read("meter.json")
    rate = int(meta["rate"])
    assert rate == 44100 and meta["gains"]["Master"] == 0
    buses = {}
    for name, db in meta["gains"].items():
        pcm = np.fromfile(folder / (name+".f32"),"<f4").reshape(-1,2)
        buses[name] = pcm * np.float32(10**(db/20))
    n = min(map(len,buses.values()))
    residual = float(np.max(abs(buses["Master"][:n]-buses["Ambience"][:n]-buses["SFX"][:n])))
    assert residual<1e-5
    # Stereo RMS windows on a common sample grid, with time in ms.
    step = rate//100
    env = {}
    for name, pcm in buses.items():
        frames = pcm[:n//step*step].reshape(-1, step*2)
        env[name] = 10*np.log10(np.maximum(1e-20,np.mean(frames**2,axis=1)))

    def quiet(name, start, stop, threshold=-80):
        vals = env[name][max(0,round(start/10)):round(stop/10)]
        edges = np.flatnonzero(vals >= threshold)
        return int((np.diff(np.r_[-1,edges,len(vals)]).max()-1)*10)

    def metrics(start,stop):
        return dict(master80=quiet("Master",start,stop),music80=quiet("Ambience",start,stop),
                    master60=quiet("Master",start,stop,-60),music60=quiet("Ambience",start,stop,-60))


    def at(key):
        return [(round(frame*1000/rate),level) for frame,tag,level in meta["marks"] if tag==key]

    def edge(t,u):
        def rms(a,b):
            x = buses["Ambience"][(t+a)*rate//1000:(t+b)*rate//1000]
            return round(float(10*np.log10(max(1e-20,np.mean(x.astype(float)**2)))),2)
        blocks = [rms(i,i+100) for i in range(0,900,100)]
        peak = np.max(abs(buses["Master"][(t-200)*rate//1000:(u+900)*rate//1000]))
        return dict(**metrics(t,u+900), before=rms(-200,0), early=rms(0,300),
                    low=min(blocks), high=max(blocks), late=rms(700,1000),
                    peak=round(float(20*np.log10(peak)),2))

    rows = []
    if at("clear"):
        log = (folder/"run.log").read_text(encoding="utf8",errors="replace")
        assert "LAB_PASS" in log and not re.search("WARNING:|ERROR:|FAIL:|Leaked instance:",log)
        heads = dict(re.findall(r"LAB_HEAD (\S+) ([0-9.]+)",log))
        for method in ["clear","tail"]:
            for t,label in at(method):
                rows.append(dict(label=label,head_ms=round(float(heads[label])*1000),**edge(t,t)))
        assert len(rows)==8
        assert all(a["head_ms"]==b["head_ms"] for a,b in zip(rows[:4],rows[4:]))
    else:
        process = read("process.json")
        assert process["goals"]==10 and process["finished"] and not any(
            process[k] for k in ("diagnostics","failures","findings","code"))
        trace = [r for r in read("audit.json")["trace"] if r.get("button")=="replay"]
        assert len(trace)==8
        for (t,level),(u,new),r in zip(at("before_replay"),at("after_replay"),trace,strict=True):
            assert level==new==r["from"]==r["to"]
            result, = [p for p in r["outgoing"] if not p[1]]
            assert result[0].endswith("/music_complete")
            reused = sum(any(p[4]==q[4] and not q[1] for q in r["incoming"])
                         for p in r["outgoing"] if p[1])
            assert sum(not p[1] for p in r["settled"])==2
            g = max(ms for ms,l in at("goal") if ms<t and l==level)
            rows.append(dict(label="L01" if level=="mutsumi_l01" else "S05",
                             dwell=t-g,head_ms=round(result[3]*1000),reused=reused,
                             released=r["released"],**edge(t,u)))
    return dict(folder=folder.name,residual=residual,rows=rows)


if __name__=="__main__":
    print(json.dumps([analyze(Path(name)) for name in sys.argv[1:]],indent=2))
