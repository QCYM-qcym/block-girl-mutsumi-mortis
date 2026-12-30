"""Compare rendered PCM, leaving evidence unchanged."""
import json
import sys
from pathlib import Path
import numpy as np
from scipy.io.wavfile import read

assets = Path(__file__).resolve().parents[3]/"production/experimental/game_feel_01/audio/exports"


def wave(key):
    hz, x = read(assets/("sfx_"+key+".wav"))
    assert hz==44100
    return x.astype(float)/32768*10**(-8/20)


disc = wave("perspective_disconnect")
shift = wave("world_shift")
n = 11025
freq = np.fft.rfftfreq(n,1/44100)
bands = [63,125,250,500,1000,2000,4000,8000]


def power(x, f):
    v = abs(np.fft.rfft(x,axis=0))**2
    return v[(freq>=f/np.sqrt(2)) & (freq<f*np.sqrt(2))].mean(axis=1).sum()


center = max(bands,key=lambda f: power(disc[:n,None], f))


def db(x):
    return round(float(10*np.log10(max(x,1e-20))),2)


def analyze(folder):
    def get(key):
        return json.loads((folder/(key+".json")).read_text(encoding="utf8"))
    run = get("process")
    assert not run["diagnostics"] and run["code"]==0
    lab = run["mode"]=="lab"
    if lab:
        assert "LAB_PASS" in (folder/"run.log").read_text(encoding="utf8",errors="replace")
    else:
        assert run["finished"] and run["goals"]==10 and not run["failures"] and not run["findings"]
        samples = get("samples")
        assert all(r[6]==-2 and -8<=r[5]<=-2 for r in samples)
        assert all(r[0] in ("mutsumi_l01","mutsumi_l04","mutsumi_l05") and r[3] and r[4]
                   for r in samples if r[5]<-2)
    meta = get("meter")
    assert meta["rate"]==44100
    def channel(name):
        x = np.fromfile(folder/(name+".f32"),"<f4").reshape(-1,2)
        return x*np.float32(10**(meta["gains"][name]/20))
    mix,fx,music = map(channel,("Master","SFX","Ambience"))
    m = min(map(len,(mix,fx,music)))
    assert abs(mix[:m]-fx[:m]-music[:m]).max()<1e-5
    rows = []
    marks = meta["marks"]
    for p,key,label,*_ in marks:
        if key not in ("disconnect","perspective_disconnect"): continue
        q = max((a for a,b,c,*_ in marks if b in ("shift","world_shift") and
                 label==c and 0<p-a<22050),default=None)
        assert q is not None or not lab
        i = p+66
        cue = disc[:n,None]
        bus = fx[i:i+n]
        target = mix[i:i+n]
        rest = target-cue
        match = (bus[:,0]@disc[:n])/(disc[:n]@disc[:n])
        assert 0.85<match<1.15,(label,match)
        item = dict(label=label,offset=(p-q)//4096 if q is not None else None,
                    disc_gain_error=db(match**2),
                    octave=db(power(cue,center)/power(rest,center)),
                    broadband=db((cue**2).mean()/(rest**2).mean()),
                    peak=db(abs(target).max()**2),step=db(abs(np.diff(target,axis=0)).max()**2))
        if q is not None:
            x = shift[p-q:p-q+n]
            y = bus[:,0]-disc[:n]
            item.update(attenuation=db((y@x/(x@x))**2))
            if lab:
                late = shift[p-q+23000:p-q+28000]
                actual = fx[i+23000:i+28000,0]
                item.update(recovered=db((late@actual/(late@late))**2))
                assert abs(item["recovered"])<0.05
            else:
                active = [r for r in samples if r[0]==label and r[3] and r[4]]
                item["lowest_trim"]=min(r[5] for r in active)
                assert active[-1][5]==-2
        rows.append(item)
    assert len(rows)==(12 if lab else 4)
    if not lab:
        assert len([r for r in rows if r["offset"]])==3
        expected = -8 if run["mode"]=="duck" else -2
        assert all(r["lowest_trim"]==expected for r in rows if r["offset"])
        s03 = next(l for _,k,l,*_ in marks if k=="enter" and "face_lock" in l)
        goal, = [p for p,k,l,*_ in marks if k=="goal" and l==s03]
        pos, = [p for p,k,l,*_ in marks if k=="world_shift" and l==s03]
        assert all(r[5]==-2 for r in samples if r[0]==s03)
        goal_x = wave("goal")[:44100]*10**(-3/20)
        delta = fx[goal+66:goal+66+44100,0]-goal_x
        run["S03"] = dict(shift_to_goal_frames=goal-pos,post_block_residual_peak=db(abs(delta[4096:]).max()**2))
        assert run["S03"]["post_block_residual_peak"] < -90
    else:
        for row in rows:
            assert row["offset"]==int(row["label"].split("_")[0])
        run["lifecycle"]="LAB_PASS"
    return dict(folder=folder.name,run=run,base=(folder/"director.sha256").read_text(),
                band_hz=center,buses=meta["gains"],peak=db(abs(mix).max()**2),rows=rows)


if __name__=="__main__":
    print(json.dumps([analyze(Path(d)) for d in sys.argv[1:]],indent=2))
