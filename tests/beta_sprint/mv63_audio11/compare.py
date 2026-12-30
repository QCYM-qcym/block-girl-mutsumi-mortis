"""Compare Godot float captures and write matched, unnormalized PCM16 previews."""
from pathlib import Path
import json
import sys
import wave
import numpy as np

if len(sys.argv)>4:
    sys.path.insert(0, sys.argv[4])
import pyloudnorm as pyln

original, candidate, out = map(Path, sys.argv[1:4])
out.mkdir()
rate = 44100
meter = pyln.Meter(rate)


def db(x):
    return round(float(20*np.log10(x)), 5)


def rms(x):
    return np.mean(x.astype(float)**2)**0.5


def capture(folder):
    m = json.loads((folder/"meter.json").read_text())
    assert m["rate"] == rate and m["gains"] == {"Master":0, "Ambience":-12, "SFX":-6}
    assert "CONTROL_OK" in (folder/"run.log").read_text(encoding="utf8", errors="replace")
    data = {}
    for name, gain in m["gains"].items():
        pcm = np.fromfile(folder/(name+".f32"), "<f4").reshape(-1,2)
        data[name] = pcm * np.float32(10**(gain/20))
    assert np.max(np.abs(data["Master"]-data["Ambience"]-data["SFX"])) < 1e-6
    assert np.max(np.abs(data["Master"])) < 1
    return data, {key:pos for pos,key,_ in m["marks"]}


a, start = capture(original)
b, end = capture(candidate)
manifest = json.loads((candidate/"project/production/experimental/game_feel_01/audio/manifest.json").read_text())
result = {"source":{p.name:(p/"director.sha256").read_text() for p in (original,candidate)},
          "unchanged_max_abs":{}, "original":{}, "candidate":{}}
for name, pos in start.items():
    if name == "goal":
        continue
    entry = (manifest["music"] | manifest["sfx"])[name]
    frames = min(rate, entry["frame_count"]) if entry["loop"] else entry["frame_count"]
    ref = a["Master"][pos:pos+frames]
    assert rms(ref)>0
    # Dummy dispatch can differ by one block between processes.
    diff = min(float(abs(ref-b["Master"][j:j+frames]).max())
               for j in range(end[name]-8192,end[name]+8193,4096))
    result["unchanged_max_abs"][name] = diff
    assert diff<1e-6, (name,diff)

def clip(data, pos, bus):
    return data[bus][pos["goal"]:pos["goal"]+int(rate*5.2)]


music = clip(a,start,"Ambience")
assert np.array_equal(music,clip(b,end,"Ambience"))
result["unchanged_max_abs"]["complete"] = 0
assert len(result["unchanged_max_abs"])==17
fx = clip(a,start,"SFX")
trimmed = clip(b,end,"SFX")
result["goal_db_change"] = db(rms(trimmed)/rms(fx))
result["goal_max_abs_error"] = float(abs(trimmed-fx*10**(-3/20)).max())
assert result["goal_db_change"]==-3 and result["goal_max_abs_error"]<1e-6
clips = []
for label,data,pos in [("original",a,start),("candidate",b,end)]:
    mix = clip(data,pos,"Master")
    for bus in data:
        x = clip(data,pos,bus)
        result[label][bus] = dict(peak_dbfs=db(abs(x).max()),
            lufs=round(float(meter.integrated_loudness(x)),2),
            early_lufs=round(float(meter.integrated_loudness(x[int(.4*rate):int(1.9*rate)])),2))
    clips.append(np.rint(mix*32767).astype("<i2"))


def write(name,pcm):
    with wave.open(str(out/(name+".wav")), "wb") as f:
        f.setparams((2,2,rate,0,"NONE","not compressed"))
        f.writeframes(pcm.tobytes())
    with wave.open(str(out/(name+".wav")), "rb") as f:
        assert f.getnframes()==len(pcm) and f.readframes(len(pcm))==pcm.tobytes()


write("A_original",clips[0])
write("B_goal_minus3dB",clips[1])
write("AB",np.vstack((clips[0],np.zeros((rate//2,2),"<i2"),clips[1])))
(out/"comparison.json").write_text(json.dumps(result,indent=2)+"\n")
print(result)
