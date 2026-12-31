"""Measure captured buses, cue counts and the lifetime of menu music."""
from pathlib import Path
import json
import sys
import numpy as np
from scipy.io.wavfile import read

rate,block=44100,4096
assets=Path(__file__).resolve().parents[3]/"production/experimental/game_feel_01/audio/exports"


def pcm(name,db):
    hz,x=read(assets/(name+".wav"))
    assert hz==rate
    return x.astype(float)/32768*10**(db/20)


def peak(x):
    assert len(x)
    return round(float(20*np.log10(max(1e-10,abs(x).max()))),2)


def quiet(x):
    b=x[:len(x)//441*441].reshape(-1,882)
    hit=np.flatnonzero(np.mean(b*b,axis=1)>=1e-8)
    return int((np.diff(np.r_[-1,hit,len(b)]).max()-1)*10)


def analyze(d):
    def get(k):
        return json.loads((d/(k+".json")).read_text(encoding="utf8"))
    run,meta,state=map(get,("process","meter","states"))
    assert run["finished"] and not any(run[k] for k in ("code","diagnostics","failures","findings"))
    def bus(key):
        return np.fromfile(d/(key+".f32"),"<f4").reshape(-1,2)*np.float32(10**(meta["gains"][key]/20))
    master,music,fx=map(bus,("Master","Ambience","SFX"))
    assert meta["rate"]==rate and meta["gains"]["Master"]==0
    marks=meta["marks"]
    rows=state["rows"]
    def press(label):
        return [i for i,k,l in marks if k=="press" and l==label]
    def snap(label):
        return next(r[1] for r in rows if r[0]==label)
    # Skip the settings preview, where Master is muted and music gain changes.
    intervals=[(0,snap("dialog_settings")),(snap("dialog_cancel"),min(map(len,(master,music,fx))))]
    residual=max(peak(master[a:b]-music[a:b]-fx[a:b]) for a,b in intervals)
    assert residual<-100
    start,end=press("select0")[0],snap("navigation")
    points=[i for i,k,_ in marks if start<=i<end and k=="ui_select"]
    assert len(points)==(40 if run["mode"]=="burst" else 6)
    unique=sorted(set(points))
    expected=pcm("sfx_ui_select",-8)
    # Compare a click segment after the previous block's short tail.
    errors=[]
    for i in unique:
        a,b=1500,3950
        errors.append(peak(fx[i+66+a:i+66+b]-expected[a:b,None]))
    nav=music[start:end]
    menu=pcm("bgm_menu",-15)
    # A stable offset throughout the burst excludes a hidden restart/second bed.
    origin=min(range(snap("new_menu")-24*block+66,snap("new_menu")+66,block),
               key=lambda j:peak(nav[:block]-menu[start-j:start-j+block]))
    nav_error=peak(nav-menu[start-origin:end-origin])
    assert nav_error<-100 and max(errors)<-100 and peak(fx[end-8192:end])<-90
    layers=[]
    surface=pcm("bgm_surface",-15)
    inner=pcm("bgm_inner",-15)
    for label,i,*_ in rows:
        if label not in ("lab","new","continue"): continue
        a=i-8192
        def fit(x):
            return min(peak(music[a:i]-x[a-j:i-j]) for j in range(i-22*block+66,a,block))
        layer=[label,fit(surface),fit(inner)]
        assert layer[1]<-100 and layer[2]>-60
        layers.append(layer)
    selected=[]
    for label in ("lab","new","continue","dialog_new","dialog_cancel_new","dialog_settings","dialog_cancel",
                  "new_return","continue_return","lab_return"):
        for i in press(label):
            selected.append([label,peak(fx[i:i+2*block]),quiet(music[i:i+rate])])
    stops=[]
    for label,i,*_ in rows:
        if label.endswith("_pause"):
            stops.append([label,peak(master[i-8192:i])])
        elif label.endswith("_menu"):
            stops.append([label,peak(fx[i-8192:i])])
    assert all(db<-90 for _,db in stops) and not rows[-2][5]
    quit_at=next(i for i,k,_ in marks if k=="quit")
    return dict(folder=d.name,process=run,residual=residual,master_peak=peak(master),
                nav=dict(events=len(points),blocks=len(unique),max_per_block=max(points.count(p) for p in unique),
                         fx_peak=peak(fx[start:end]),attack_error=max(errors),music_error=nav_error,
                         music_quiet_ms=quiet(nav),tail=peak(fx[end-8192:end])),
                layers=layers,actions=selected,stops=stops,shutdown=rows[-2:],quit_fx=peak(fx[quit_at:]))


if __name__=="__main__":
    print(json.dumps([analyze(Path(d)) for d in sys.argv[1:]],indent=2))
