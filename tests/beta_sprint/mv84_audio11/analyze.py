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
    assert report["finished"] and not any(report[k] for k in ("code","failures","findings"))
    assert all(w=="WARNING: Image format RGB8 not supported by hardware, converting to RGBA8." for w in report["diagnostics"])
    assert len(rows)==30 and meta["rate"]==44100
    candidate=report["mode"]=="candidate"
    def channel(name):
        return np.fromfile(d/(name+".f32"),"<f4").reshape(-1,2)
    master,music,fx=map(channel,("Master","Ambience","SFX"))
    hz,x=read(assets/"sfx_ui_select.wav")
    assert hz==44100 and x.ndim==1
    src=x.astype(float)/32768*10**(-2/20)
    results=[]
    for label,accepted,n,gains,mute,zero in rows:
        a,r,i,b=[p for p,k,l in meta["marks"] if l==label]
        mode=label.split("_")[0]
        assert n==int(candidate and accepted) and mute==(mode=="muted") and zero==(mode=="zero")
        expected=np.zeros_like(fx[a:b])
        offset=None
        if n:
            from scipy.signal import correlate
            j=int(correlate(fx[a:b,0],src,mode="valid").argmax())
            offset=j+a-r
            assert -4096<=offset<=i-r+4096+66,(label,offset)
            expected[j:j+len(src)]=src[:,None]
        err=peak(fx[a:b]-expected)
        assert err<-90,(label,err)
        g=0 if zero else 10**(gains["SFX"]/20)
        component=master[a:b]-music[a:b]*10**(gains["Ambience"]/20)
        out=component*(0 if mute else 10**(gains["Master"]/20))
        error=peak(out-expected*g*(0 if mute else 1))
        assert error<-90,(label,error)
        results.append(dict(label=label,count=n,offset_frames=offset,source_error=err,
                            output_error=error,ui_peak=peak(out)))
    start=meta["marks"][0][0]
    gap=quiet(music[start:])
    assert gap==0 and peak(master)<0
    return dict(run=d.name,checks=report["checks"],accepted=sum(row[1] for row in rows),
                cues=sum(row[2] for row in rows),music_gap_ms=gap,master_peak=peak(master),
                graphics_warnings=len(report["diagnostics"]),trials=results)


if __name__=="__main__":
    print(json.dumps([analyze(Path("E:/godot/qa")/("mv84-audio11-"+label)) for label in sys.argv[1:]],indent=2))
