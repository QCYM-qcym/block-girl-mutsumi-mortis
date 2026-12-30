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
    trace = [r for r in read("audit.json")["trace"] if r.get("button") in ("next","main")]
    assert [r["button"] for r in trace]==["next"]*9+["main"]
    for j,(r,(t,old),(u,new),(g,goal)) in enumerate(zip(trace,at("before_next")+at("before_main"),
            at("after_next")+at("after_main"),at("goal"),strict=True)):
        assert old==goal==r["from"] and new==r["to"] and not r["retained"]
        result,=[p for p in r["outgoing"] if not p[1]]
        assert result[0].endswith("/music_complete")
        target={"music_menu"} if j==9 else {"music_surface","music_inner"}
        tail=[]
        max_count=0
        for ms,_,voices in r["curve"]:
            live=[p for p in voices if not p[1]]
            names=[p[0].split("/")[-1] for p in live]
            assert len(names)==len(set(names)) and set(names)<=target|{"music_complete"},names
            max_count=max(max_count,len(live))
            for p in live:
                if p[0].endswith("/music_complete"):
                    assert p[4]==result[4]
                    tail.append((ms,p[2]))
        assert all(y[1]<=x[1] for x,y in zip(tail,tail[1:]))
        final=[p[0].split("/")[-1] for p in r["settled"] if not p[1]]
        assert sorted(final)==sorted(target)
        release,=[ms for key,ms in r["released"] if key=="complete"]
        # Anchor to the return from the action as well as the button: loads
        # can take longer than the first three 100 ms windows.
        post = buses["Ambience"][u*rate//1000:(u+900)*rate//1000].reshape(9,-1)
        windows = 10*np.log10(np.maximum(1e-20,np.mean(post.astype(float)**2,axis=1)))
        rows.append(dict(post_min=round(float(windows.min()),2),post_max=round(float(windows.max()),2),
                         source=old,target=new or "menu",dwell=t-g,load=r["elapsed_ms"],
                         last_tail=tail[-1][0] if tail else None,release=release,max_active=max_count,
                         **edge(t,u)))
    return dict(folder=folder.name,process=process,residual=residual,rows=rows)


if __name__=="__main__":
    print(json.dumps([analyze(Path(d)) for d in sys.argv[1:]],indent=2))
