"""Offline checks on Godot bus captures. Never write to the evidence directory."""
from pathlib import Path
import json
import sys
import numpy as np
from scipy.signal import correlate
from scipy.io.wavfile import read

audio = Path(__file__).resolve().parents[3]/"production/experimental/game_feel_01/audio"
assets = json.loads((audio/"manifest.json").read_text())["sfx"]


def db(value):
    return round(float(20*np.log10(max(value,1e-10))),2)


def rms(x):
    return db(np.sqrt(np.mean(x*x)))


def quiet(x):
    b = x[:len(x)//441*441].reshape(-1,882)
    hits = np.flatnonzero(np.mean(b*b,axis=1)>=1e-8)
    return int(10*(max(np.diff(np.r_[-1,hits,len(b)]))-1))


def analyze(folder):
    def get(name):
        return json.loads((folder/(name+".json")).read_text(encoding="utf8"))
    process,meta,trace = map(get,("process","meter","frames"))
    assert all(w=="WARNING: Image format RGB8 not supported by hardware, converting to RGBA8." for w in process["diagnostics"])
    assert process["finished"] and not any(process[k] for k in ("failures","findings","code"))
    rate = int(meta["rate"])
    assert rate==44100 and meta["gains"]["Master"]==0
    def channel(name):
        x = np.fromfile(folder/(name+".f32"),"<f4").reshape(-1,2)
        return x*np.float32(10**(meta["gains"][name]/20))
    master,music,fx = map(channel,("Master","Ambience","SFX"))
    n = min(map(len,(master,music,fx)))
    residual = float(np.max(abs(master[:n]-music[:n]-fx[:n])))
    assert residual<1e-5
    marks = meta["marks"]
    levels = [m[2] for m in marks if m[1]=="enter"]
    assert len(levels)==process["goals"]
    rows = []
    for pos,key,level,*_ in marks:
        if key not in assets or key.startswith("ui_"): continue
        hz,wav = read(audio/"exports"/Path(assets[key]["path"]).name)
        assert hz==rate and wav.ndim==1
        # Dummy mixer offset measured by correlation; search across a block
        # boundary and use a longer template for slow attack cues.
        target = -11 if key=="goal" else -8
        length = min(len(wav),32000 if key in ("goal","world_shift") else 11025)
        x = wav[:length].astype(float)/32768
        y = fx[pos:pos+length+8192,0].astype(float)
        c = correlate(y,x,mode="valid",method="fft")
        offsets = np.array([66,4162,8258])
        offsets = offsets[offsets<len(c)]
        lag = int(offsets[c[offsets].argmax()])
        z = y[lag:lag+len(x)]
        gain = float(c[lag]/(x@x))
        corr = float(c[lag]/max(1e-15,np.linalg.norm(x)*np.linalg.norm(z)))
        start = pos+lag
        segment = slice(start,start+len(x))
        cue = x[:,None]*10**(target/20)
        bed = music[segment]
        rest = master[segment]-cue
        # Same-band energy at the cue's strongest octave, in both ears.
        freq = np.fft.rfftfreq(len(x),1/rate)
        def bands(a):
            power = (abs(np.fft.rfft(a,axis=0))**2).mean(axis=1)
            return np.array([power[(freq>=f/np.sqrt(2))&(freq<f*np.sqrt(2))].sum()
                             for f in [63,125,250,500,1000,2000,4000,8000]])
        b = bands(cue)
        j = b.argmax()
        row = dict(level=levels.index(level)+1,key=key,pos=pos,lag=lag,corr=round(corr,3),
                   gain=db(gain),matched=abs(db(gain)-target)<=1 and corr>=0.25,cue=rms(cue),music=rms(bed),rest=rms(rest),
                   band=[63,125,250,500,1000,2000,4000,8000][j],
                   margin=db(np.sqrt(b[j]/max(1e-15,bands(rest)[j]))))
        if key in ("goal","world_shift"):
            # Early vs strongest 100 ms, same mix window.
            windows = [slice(j,j+4410) for j in range(0,len(x)-4409,4410)]
            best = max(windows,key=lambda w:rms(cue[w]))
            row.update(attack=round(rms(cue[:4410])-rms(rest[:4410]),2),
                       strongest=round(rms(cue[best])-rms(rest[best]),2))
            span = slice(pos,pos+rate)
            row.update(music1s=rms(music[span]),fx1s=rms(fx[span]),peak=db(abs(master[span]).max()),
                       music_quiet_ms=quiet(music[span]),master_quiet_ms=quiet(master[span]))
        rows.append(row)
    assert sum(r["key"]=="goal" for r in rows)==len(levels)

    events = trace.get("events",[])
    overlap = []
    for r in rows:
        if r["key"]!="world_shift" or r["matched"]:
            continue
        goal_pos = next(m[0] for m in marks if m[1]=="goal" and m[0]>=r["pos"])
        p = goal_pos+66
        early = fx[r["pos"]:goal_pos,0]
        shift_x = read(audio/"exports"/Path(assets["world_shift"]["path"]).name)[1].astype(float)/32768
        expected = np.r_[np.zeros(66),shift_x*10**(-8/20)][:len(early)]
        goal = read(audio/"exports"/Path(assets["goal"]["path"]).name)[1][:44100].astype(float)/32768
        diff = fx[p:p+44100,0]-goal*10**(-11/20)
        overlap.append(dict(level=r["level"],before_goal=len(early),minus_goal_peak=db(abs(diff).max()),after_block=db(abs(diff[4096:]).max()),
                            early_peak=db(abs(early).max()) if len(early) else None,
                            early_error=db(abs(early-expected).max()) if len(early) else None,
                            pause=[[m[2]["paused"],m[3],m[2]["playing"]] for m in events
                                   if m[0]=="result" and m[1]==levels[r["level"]-1]]))
    shift = next(a for a in trace["actions"] if a[0]==levels[-1] and a[1]["kind"]==1)
    _,_,begin,accepted,done = shift
    frames = trace["frames"]
    def ms(us):
        return round(us/1000,2)
    def inspect(a,b):
        left = max(1,a[1]-4096)
        right = min(n,b[1]+4096)
        part = master[left:right]
        diff = abs(master[left:right]-master[left-1:right-1]).max(axis=1)
        idx = int(diff.argmax())+left
        return dict(offset=ms(a[0]-begin[0]),duration=ms(b[0]-a[0]),samples=b[1]-a[1],
                    music_quiet=quiet(music[left:right]),master_quiet=quiet(part),
                    peak=db(abs(part).max()),step=db(diff.max()),at=idx,
                    music_step=db(abs(music[idx]-music[idx-1]).max()),
                    fx_step=db(abs(fx[idx]-fx[idx-1]).max()))
    gaps = [inspect(a,b) for a,b in zip(frames,frames[1:]) if a[0]<=done[0] and b[0]>=begin[0]]
    route = [inspect(a,b) for a,b in zip(frames,frames[1:]) if b[0]-a[0]>=50000]
    span = slice(begin[1]-4096,done[1]+rate)
    samples = master[span]
    diff = abs(np.diff(samples,axis=0)).max(axis=1)
    # Check whether the largest derivative belongs to the authored shift waveform.
    hit = next(r for r in rows if r["key"]=="world_shift" and r["level"]==len(levels))
    _,source = read(audio/"exports"/Path(assets["world_shift"]["path"]).name)
    i = hit["pos"]+hit["lag"]
    y = fx[i:i+len(source),0].astype(float)
    x = source.astype(float)/32768
    gain = 10**(-8/20)
    # Stop before another SFX can enter this bus.
    stop = min([m[0]-i for m in marks if m[0]>hit["pos"] and m[1] in assets]+[len(x)])
    error = y[:stop]-x[:stop]*gain
    match = dict(samples=stop,gain=db(gain),residual_peak=db(abs(error).max()),rms=rms(error),
                 fx_max_step=db(abs(np.diff(y[:stop])).max()),source_step=db(abs(np.diff(x[:stop]*gain)).max()))
    # Find each stereo bed's sample origin before the switch. Fit only two
    # scalar gains per channel (linear ramps shared by both stereo channels).
    pcm = np.stack([read(audio/"exports"/("bgm_"+key+".wav"))[1].astype(float)/32768
                    for key in ("surface","inner")],axis=-1)
    a = hit["pos"]-8192
    base = music[a:a+8192].astype(float)
    orig = min(range(a-44100//4096*4096*6+66,a,4096),key=lambda j:np.mean((base-pcm[a-j:a-j+8192,:,0]*10**(-15/20))**2))
    blocks = []
    for j in range(begin[1]-4096,hit["pos"]+45056,4096):
        z = music[j:j+4096].flatten()
        w = pcm[j-orig:j-orig+4096].reshape(-1,2)
        w = np.column_stack([w,w*np.repeat(np.arange(4096)/4096,2)[:,None]])
        chunks = []
        for u,v in zip(np.split(w,8),np.split(z,8)):
            coeff = np.linalg.lstsq(u,v,rcond=None)[0]
            chunks.append(abs(v-u@coeff).max())
        g = np.linalg.lstsq(w,z,rcond=None)[0]
        blocks.append([j-hit["pos"],*np.round(g[:2]+g[2:]*.5,5).tolist(),db(max(chunks))])
    def stats(values):
        return np.round(np.percentile(values,[0,50,100]),2).tolist() if values else []
    summary = {}
    for key in sorted({r["key"] for r in rows}):
        hits = [r for r in rows if r["key"]==key]
        ok = [r for r in hits if r["matched"]]
        summary[key] = dict(count=len(hits),matched=len(ok),
                            above_music=stats([r["cue"]-r["music"] for r in ok]),
                            above_rest=stats([r["cue"]-r["rest"] for r in ok]),
                            octave_margin=stats([r["margin"] for r in ok]))
    for r in rows:
        if not r["matched"]:
            for key in ("cue","rest","margin","band","attack","strongest"):
                r.pop(key,None)
    return dict(name=folder.name,summary=summary,process=process,display=trace["display"],renderer=trace["renderer"],
                overlap=overlap,residual=residual,peak=db(abs(master).max()),levels=levels,
                shift=dict(request=ms(accepted[0]-begin[0]),settle=ms(done[0]-begin[0]),
                           mix_frames=done[1]-begin[1],quiet=quiet(samples),max_step=db(diff.max()),
                           max_second=db(abs(np.diff(samples,n=2,axis=0)).max()),
                           waveform=match,bed_origin=orig,blocks=blocks,frames=gaps,
                           events=[[key,ms(s[0]-begin[0]),s[1]-begin[1]] for key,s,*_ in events if key!="result"
                                   if begin[0]<=s[0]<=done[0]]),
                long_frames=route,rows=[r for r in rows if r["key"] in ("goal","world_shift")])


if __name__=="__main__":
    print("[")
    print(",\n".join(json.dumps(analyze(Path(d))) for d in sys.argv[1:]))
    print("]")
