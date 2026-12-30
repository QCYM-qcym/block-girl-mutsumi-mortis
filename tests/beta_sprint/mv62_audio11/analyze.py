import json
import sys
from collections import Counter
from pathlib import Path
import numpy as np

folder = Path(sys.argv[1])
sys.path.insert(0, str(Path(sys.argv[3]) if len(sys.argv)>3 else folder / "metrics"))
import pyloudnorm as pyln


def read(name):
    return json.loads((folder / name).read_text(encoding="utf8"))


info, audit, process = map(read, ("meter.json", "audit.json", "process.json"))
assert process["finished"] and not any(process[k] for k in ("diagnostics", "failures", "findings", "code"))
rate = int(info["rate"])
marks = info["marks"]
meter = pyln.Meter(rate)
gains = info["gains"]
assert gains["Master"] == 0


def channel(name):
    raw = np.fromfile(folder / (name + ".f32"), "<f4").reshape(-1, 2)
    return raw * np.float32(10 ** (gains[name]/20))


master, music, sfx = map(channel, ("Master", "Ambience", "SFX"))
length = min(map(len, (master, music, sfx)))
residual = np.max(np.abs(master[:length] - (music[:length]+sfx[:length])))
assert residual < 1e-5, residual


def db(x):
    return round(float(20*np.log10(max(1e-10, float(x)))), 2)


def rms(x):
    return db(np.sqrt(np.mean(x*x)))


def lu(x):
    return round(float(meter.integrated_loudness(x)), 2)


def stats(a):
    if not len(a):
        return None
    return dict(n=len(a), low=min(a), median=round(float(np.median(a)), 2), high=max(a))


def times(key, level=None):
    return [int(m[0]) for m in marks if m[1] == key and (level is None or m[2] == level)]


def clip(x, start, a, b):
    return x[start+round(a*rate):start+round(b*rate)]


def fade(start, bus):
    blocks = [rms(clip(bus, start, i/10, (i+1)/10)) for i in range(10)]
    return blocks


def quiet_ms(x):
    # Longest run of 10 ms stereo windows under -80 dBFS RMS.
    w = rate//100
    b = x[:len(x)//w*w].reshape(-1, w*2)
    hits = np.flatnonzero(np.mean(b*b, axis=1) >= 1e-8)
    return int(10*(max(np.diff(np.r_[-1, hits, len(b)]))-1))


def world_segments(level, world):
    spans = []
    first = None
    for frame, _, _, value in [m for m in marks if m[1]=="world" and m[2]==level]:
        if value == world:
            if first is None:
                first = frame
            last = frame
        elif first is not None:
            spans.append((first,last))
            first = None
    if first is not None:
        spans.append((first,last))
    # Trim one mixer block at each boundary, then use nonoverlapping half seconds.
    return [lu(music[i:i+rate//2]) for a,b in spans
            for i in range(a+4096, b-4096-rate//2+1, rate//2)]


levels = []
worlds = [[], []]
counts = Counter(c[3] for c in audit["cues"])
assert counts == Counter(m[1] for m in marks if m[1] in counts)
for m in marks:
    if m[1] != "enter":
        continue
    start, _, level = m
    spawn, = times("spawn", level)
    goal, = times("goal", level)
    assert times("music:complete", level) and goal > spawn
    local = Counter(c[3] for c in audit["cues"] if c[2]==level)
    data = [world_segments(level,w) for w in (0,1)]
    for w in (0,1):
        worlds[w].extend(data[w])
    levels.append(dict(id=level, cues=local, route_s=round((goal-spawn)/rate,2),
                       surface=stats(data[0]), inner=stats(data[1]),
                       entry_rms=fade(start,music), entry_quiet_ms=quiet_ms(music[start:spawn]),
                       route_quiet_ms=quiet_ms(music[spawn:goal]),
                       goal_music=lu(clip(music,goal,0.4,1.9)), goal_mix=lu(clip(master,goal,0.4,1.9)),
                       master_peak=db(abs(master[start:goal+rate]).max())))

rolls = []
for frame in times("cube_roll"):
    # Exclude overlapping nearby event starts. Include the expected mixing latency.
    if any(frame-0.22*rate < n[0] < frame+0.25*rate and n[1] in counts
           and n[1] != "cube_roll" for n in marks):
        continue
    fx = rms(clip(sfx,frame,0,0.25))
    bed = rms(clip(music,frame,0,0.25))
    rolls.append([fx,bed,round(fx-bed,2)])
routes = sum(l["route_s"] for l in levels)
summary = dict(process=process, rate=rate, gains=gains, frames=list(map(len,(master,music,sfx))),
               residual=float(residual), master_peak=db(abs(master).max()), master_lufs=lu(master),
               menu_lufs=lu(music[rate:times("menu")[0]]), menu_fade=fade(0,music),
               return_fade=fade(times("main")[0],music), surface=stats(worlds[0]), inner=stats(worlds[1]),
               result=stats([l["goal_music"] for l in levels]),
               shifts=[fade(i,music) for i in times("world_shift")],
               shift_quiet_ms=[quiet_ms(clip(music,i,0,0.75)) for i in times("world_shift")],
               roll_sfx_rms=stats([r[0] for r in rolls]), roll_bed_rms=stats([r[1] for r in rolls]),
               roll_margin=stats([r[2] for r in rolls]), route_seconds=round(routes,2),
               rolls_per_minute=round(counts["cube_roll"]*60/routes,2),
               repeated_identity=sum(n-1 for n in Counter(tuple(c[1:]) for c in audit["cues"]).values()),
               counts=counts, levels=levels)
def gaps(signal):
    w = rate//100
    windows = signal[:len(signal)//w*w].reshape(-1,w*2)
    i = np.flatnonzero(np.mean(windows*windows,axis=1) >= 1e-8)
    return [[round((a+1)*0.01,2), int(10*(b-a-1))] for a,b in zip(i,i[1:]) if b-a>=4]


summary["master_quiet_runs_s_ms"] = gaps(master)
summary["music_quiet_runs_s_ms"] = gaps(music)
summary["transition_s"] = {key:[round(i/rate,3) for i in times(key)]
                            for key in ("enter","world_shift","goal","main")}
summary["non_goal_shift_quiet_ms"] = [quiet_ms(clip(music,i,0,0.75)) for i in times("world_shift")
                                       if not any(i<=j<i+rate*.75 for j in times("goal"))]
summary["all_roll_margin"] = stats([round(rms(clip(sfx,i,0,.35))-rms(clip(music,i,0,.35)),2)
                                    for i in times("cube_roll")])
summary["roll_spacing_ms"] = stats([round((b[0]-a[0]),1) for a,b in zip(
    [c for c in audit["cues"] if c[3]=="cube_roll"],
    [c for c in audit["cues"] if c[3]=="cube_roll"][1:]) if a[2]==b[2]])
control = Path(sys.argv[2])
c = json.loads((control/"meter.json").read_text())
assert info["rate"] == c["rate"] and c["gains"] == gains
folder = control
cm, ca, cs = map(channel, ("Master","Ambience","SFX"))
assert np.max(abs(cm-ca-cs)) < 1e-5
summary["control"] = {}
for i, cue, _ in c["marks"]:
    duration = {"cube_roll":.5,"cube_contact":.5,"world_shift":1.3,"goal":5.2}.get(cue,10)
    sec = clip(cm,i,0,duration)
    measurement = dict(s=duration, lufs=lu(sec), rms=rms(sec), peak=db(abs(sec).max()))
    if cue=="goal":
        measurement["music_lufs"] = lu(clip(ca,i,0,duration))
        measurement["sfx_lufs"] = lu(clip(cs,i,0,duration))
        measurement["music_first_1_5_s"] = lu(clip(ca,i,.4,1.9))
    summary["control"][cue]=measurement
# Compare each routed roll with the first 3000 frames of the control cue.
# Include one adjacent Dummy block on each side but never two separate rolls.
templates = {name:pos for pos,name,_ in c["marks"]}
for name in ("cube_roll", "cube_contact"):
    pos = templates[name]
    t = cs[pos:pos+3000].astype(float)
    control_rms = rms(clip(cs,pos,0,.25))
    summary["control"][name]["rms_250ms"] = control_rms
    unmatched = []
    scores = []
    for f in times(name):
        k = max(float((sfx[j:j+len(t)]*t).sum()/(t*t).sum()) for j in (f-4096,f,f+4096))
        scores.append(round(k,3))
        if k < 0.5:
            unmatched.append([f, [r[1:3] for r in marks if abs(r[0]-f)<=4096 and r[1]!="world"]])
    summary[name+"_projection"] = dict(scores=stats(scores), below_half=unmatched)
summary["reference_roll_margin"] = stats([round(summary["control"]["cube_roll"]["rms_250ms"]-
                                                rms(clip(music,i,0,.25)),2) for i in times("cube_roll")])
summary["control"]["goal"]["sfx_first_1_5_s"] = lu(clip(cs,templates["goal"],.4,1.9))
print(json.dumps(summary, indent=2,allow_nan=False))
