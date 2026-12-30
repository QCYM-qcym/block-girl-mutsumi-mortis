"""Check emitted signals and PCM independently. Master capture is pre-fader."""
import json
from pathlib import Path
import sys
import numpy as np
from scipy.io.wavfile import read

assets=Path(__file__).resolve().parents[3]/"production/experimental/game_feel_01/audio/exports"


def peak(x):
    return round(float(20*np.log10(max(abs(x).max(),1e-10))),2)


def quiet(x):
    b=x[:len(x)//441*441].reshape(-1,882)
    audible=np.flatnonzero((b*b).mean(axis=1)>=1e-8)
    return int((np.diff(np.r_[-1,audible,len(b)]).max()-1)*10)


def analyze(d):
    def get(k):
        return json.loads((d/(k+".json")).read_text(encoding="utf8"))
    report,meta,rows=map(get,("process","meter","trials"))
    assert report["finished"] and not any(report[k] for k in ("code","diagnostics","failures","findings"))
    assert len(rows)==21 and meta["rate"]==44100
    candidate=report["mode"]=="candidate"
    def channel(name):
        return np.fromfile(d/(name+".f32"),"<f4").reshape(-1,2)
    master,music,fx=map(channel,("Master","Ambience","SFX"))
    marks=meta["marks"]
    results=[]
    for label,kind,mode,us,count,gains,mute,zero in rows:
        a,i,b=[p for p,k,l in marks if l==label]
        name="ui_select" if kind=="lab" else "ui_back"
        hz,x=read(assets/("sfx_"+name+".wav"))
        assert hz==44100 and x.ndim==1
        src=x.astype(float)/32768*10**(-2/20)
        assert count==int(candidate) and mute==(mode=="muted") and zero==(mode=="zero")
        expected=np.zeros_like(fx[a:b])
        if candidate:
            expected[i+66-a:i+66-a+len(src)]=src[:,None]
        err=peak(fx[a:b]-expected)
        # Detect voices before the candidate call, doubles, truncation or stale tails.
        assert err<-90,(label,err)
        g=0 if zero else 10**(gains["SFX"]/20)
        # Ignore preview gain ramp at the beginning of the callback.
        component=master[i:b]-music[i:b]*10**(gains["Ambience"]/20)
        out=component*(0 if mute else 10**(gains["Master"]/20))
        error=peak(out-expected[i-a:]*g*(0 if mute else 1))
        assert error<-90,(label,error)
        assert abs(gains["SFX"]-(-12.0206 if mode=="half" else -6))<0.01 or zero
        results.append(dict(label=label,handled_ms=round(us/1000,1),count=count,
                            press_to_mark_frames=i-a,source_error=err,master_component=peak(out),
                            output_error=error,mute=mute,zero=zero,
                            mix_quiet_ms=quiet(master[a:b]) if kind=="lab" and not mute else None,
                            music_quiet_ms=quiet(music[a:b]*10**(-12/20)) if kind=="lab" else None))
    return dict(folder=d.name,process=report,rows=results)


if __name__=="__main__":
    print(json.dumps([analyze(Path(d)) for d in sys.argv[1:]],indent=2))
