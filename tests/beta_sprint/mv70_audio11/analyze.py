"""Summarize mv62 bus captures at Shell transitions without writing to evidence."""
import json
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
    process = read("process.json")
    assert process["goals"]==10 and process["finished"] and not any(
        process[k] for k in ("diagnostics","failures","findings","code"))
    trace = [r for r in read("audit.json")["trace"] if r.get("button")=="replay"]
    assert len(trace)==10
    for (t,level),(u,new),r in zip(at("before_replay"),at("after_replay"),trace,strict=True):
        assert level==new==r["from"]==r["to"]
        classic = level=="mutsumi_l01"
        results = [p for p in r["outgoing"] if not p[1]]
        reused = sum(any(p[4]==q[4] and not q[1] for q in r["incoming"])
                     for p in r["outgoing"] if p[1])
        assert reused==(0 if classic else 2)
        assert sum(not p[1] for p in r["settled"])==2
        g = max(ms for ms,l in at("goal") if ms<t and l==level)
        item = dict(label="L01" if classic else "S05",dwell=t-g,reused=reused)
        if results:
            result, = results
            assert result[0].endswith("/music_complete")
            assert any(p[4]==result[4] for p in r["incoming"])==classic
            gains = [(ms,p[2]) for ms,_,voices in r["curve"] for p in voices if p[4]==result[4]]
            if classic:
                assert gains and 300<=gains[-1][0]<=510
                assert all(b[1]<=a[1] for a,b in zip(gains,gains[1:]))
            else:
                assert not gains
            item.update(last_seen_ms=gains[-1][0] if gains else None,
                        released=r["released"],**edge(t,u))
        else:
            assert t-g>5000 and not any(p[0].endswith("/music_complete") for p in r["incoming"])
            item.update(expired=True)
        rows.append(item)
    assert sum(x.get("expired",False) for x in rows)==2
    return dict(folder=folder.name,director_sha256=(folder/"director.sha256").read_text(),
                residual=residual,process=process,rows=rows)


if __name__=="__main__":
    print(json.dumps([analyze(Path(name)) for name in sys.argv[1:]],indent=2))
