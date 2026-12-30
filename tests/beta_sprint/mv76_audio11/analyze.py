"""Inspect isolated Godot stereo bus captures without modifying them."""
import json
from pathlib import Path
import sys
import numpy as np
from scipy.io.wavfile import read

rate,block = 44100,4096
hz,wave = read(Path(__file__).resolve().parents[3]/"production/experimental/game_feel_01/audio/exports/bgm_menu.wav")
assert hz==rate
wave = wave.astype(float)/32768*10**(-15/20)


def peak(x):
    return round(float(20*np.log10(max(1e-10,abs(x).max()))),2)


def analyze(d):
    def get(name):
        return json.loads((d/(name+".json")).read_text(encoding="utf8"))
    process,meta=map(get,("process","meter"))
    control=process["mode"]=="control"
    if control:
        assert "PLAIN_PASS" in (d/"run.log").read_text(encoding="utf8",errors="replace")
    details=[] if control else get("details")
    assert (control or process["finished"]) and not any(process[k] for k in ("code","diagnostics","failures","findings"))
    assert meta["rate"]==rate
    def bus(name):
        return np.fromfile(d/(name+".f32"),"<f4").reshape(-1,2)*np.float32(10**(meta["gains"][name]/20))
    master,music,fx=map(bus,("Master","Ambience","SFX"))
    n=min(map(len,(master,music,fx)))
    assert peak(master[:n]-music[:n]-fx[:n]) < -100
    marks=meta["marks"]
    def pos(key,label):
        p,=[i for i,k,l in marks if k==key and l==label]
        return p
    def snapshot(key,label):
        row,=[r for r in details if r[:2]==[label,key]]
        return row[2:]
    pause=[]
    for label in [] if control else ["L01_inner","L01_surface","S01_inner","S01_exit"]:
        a,b=pos("before",label), pos("paused",label)
        signal=master[a:b]
        nonzero=np.flatnonzero(abs(signal).max(axis=1)>1e-5)
        tail=int(nonzero[-1])+1 if len(nonzero) else 0
        row=dict(label=label,tail_ms=round(tail*1000/rate,1),silent_peak=peak(signal[2*block:]),
                 blend=snapshot("before",label)[1])
        assert row["silent_peak"]<-90
        if label.endswith("inner"):
            v1,v2=[snapshot(k,label)[0] for k in ("before","resume")]
            row["heads"]=[[x[0],round(1000*(y[2]-x[2]),2)] for x in v1 for y in v2 if x[1]==y[1]]
            assert len(row["heads"])>=2
            assert all(-1<=p<=200 for _,p in row["heads"])
            end=pos("settled",label)
            row["settled_fx"]=peak(fx[end-8192:end])
            assert row["settled_fx"]<-90
        else:
            i,j=pos("exit",label),pos("returned",label)
            row["exit_fx"]=peak(fx[i:j])
            row["menu_peak"]=peak(music[j-8192:j])
            assert row["exit_fx"]<-90 and row["menu_peak"]>-70
        pause.append(row)
    ui=[]
    for i,k,l in marks:
        if k=="ui_select":
            ui.append([i,peak(fx[i:i+2*block]),peak(fx[i+2*block:i+3*block])])
    end=pos("idle","menu")
    origin=min(range(66,rate,block),key=lambda i:peak(music[rate:rate+8192]-wave[rate-i:rate-i+8192]))
    loops=[]
    for seam in range(origin+len(wave),end-block,len(wave)):
        window=music[seam-block:seam+block]
        target=np.concatenate((wave[-block:],wave[:block]))
        deviations=np.flatnonzero(abs(window-target).max(axis=1)>1e-5)-block
        loops.append(dict(seam=seam,deviations=deviations[:10].tolist(),count=len(deviations),
                          seam_values=window[block].astype(float).tolist(),
                          master_values=master[seam].astype(float).tolist(),step=peak(np.diff(window[block-1:block+1],axis=0)),
                          error=peak(window-target),period_error=peak(window[block:]-music[seam-len(wave):seam-len(wave)+block])
                          if seam>origin+len(wave) else None))
    start=origin+rate
    expected=wave[(np.arange(start,end)-origin)%len(wave)]
    return dict(evidence=d.name,process=process,peak=peak(master),idle_fx=peak(fx[rate:end]),
                idle_errors=int((abs(music[start:end]-expected).max(axis=1)>1e-5).sum()),idle_error=peak(music[start:end]-expected),origin=origin,loops=loops,
                menu_restarted=None if control else snapshot("idle","menu")[0][0][1]!=snapshot("nav","menu")[0][0][1],
                ui=ui,pause=pause)


if __name__=="__main__":
    print(json.dumps([analyze(Path(d)) for d in sys.argv[1:]],indent=2))
