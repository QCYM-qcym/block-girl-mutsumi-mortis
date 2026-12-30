"""Summarize mv62 bus captures at Shell transitions without writing to evidence."""
import json
from pathlib import Path
import sys
import numpy as np


def analyze(folder):
    def read(name):
        return json.loads((folder / name).read_text(encoding="utf8"))

    meta, audit, process = map(read, ("meter.json","audit.json","process.json"))
    assert process["goals"] == 14 and process["finished"] and not process["code"]
    # Preserve failed checks in the output so a diagnostic run can still be measured.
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
        return [(round(frame*1000/rate),level) for frame,tag,level in meta["marks"] if tag.startswith(key)]

    before, after, goals = map(at, ("before_", "after_", "goal"))
    states = [r for r in audit["trace"] if "button" in r]
    assert len(before)==len(after)==len(states)==15 and len(goals)==14
    rows = []
    for i, ((t,old),(u,new),row) in enumerate(zip(before,after,states)):
        assert old==row["from"] and new==row["to"]
        item = dict(action=row["button"],src=old,dst=new,button_ms=t,after_ms=u,
                    load_and_frame_ms=row["elapsed_ms"],retained=row["retained"],
                    released_ms=row["released"],edge=metrics(t,u+900))
        for phase in ("outgoing","incoming","settled"):
            item[phase] = [[p[0].split("/")[-1],round(p[2],1)] for p in row[phase] if not p[1]]
        if i:
            g, level = goals[i-1]
            assert level==old
            item.update(goal_ms=g,dwell_ms=t-g,goal_edge=metrics(g-150,g+500),
                        result_tail=metrics(g+500,t))
        # Do not attribute a result that already went silent to a Replay gap.
        block = t*rate//1000
        block = round(block/4096)*4096
        pcm = buses["Master"][block-8192:block+4096*8].reshape(-1,4096,2)
        item["master_blocks_dbfs"] = np.round(10*np.log10(np.maximum(
            1e-20,np.mean(pcm.astype(float)**2, axis=(1,2)))),1).tolist()
        item["reused"] = [v[0].split("/")[-1] for v in row["outgoing"] if v[1]
                          and any(n[4]==v[4] and not n[1] for n in row["incoming"])]
        rows.append(item)
    return dict(evidence=folder.name,process=process,residual=residual,rows=rows)


print(json.dumps([analyze(Path(arg)) for arg in sys.argv[1:]],indent=2))
