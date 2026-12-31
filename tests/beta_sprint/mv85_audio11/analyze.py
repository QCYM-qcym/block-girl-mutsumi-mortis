"""Check the original 30 trials and additional overlapping toolbar requests."""
from pathlib import Path
import json
import hashlib
import sys
import numpy as np

here = Path(__file__).resolve().parent
d = Path("E:/godot/qa") / ("mv85-audio11-" + sys.argv[1])
legacy = here.parent / "mv84_audio11/analyze.py"
scope = {"__file__":str(legacy), "__name__":"meter84"}
src = legacy.read_text(encoding="utf8")
assert src.count('report["mode"]=="candidate"') == 1
exec(compile(src.replace('report["mode"]=="candidate"', 'report["mode"]=="menu"'), str(legacy), "exec"), scope)
result = scope["analyze"](d)
result["sha256"] = {}
for name in ("game/shell/visual_02/menu_view.gd", "game/shell/visual_02/character_backdrop.gd",
             "game/shell/game_feel_host.gd", "game/feel/audio/audio_director.gd"):
    src = (here.parents[2]/name).read_bytes()
    assert (d/"project"/name).read_bytes() == src
    result["sha256"][name] = hashlib.sha256(src).hexdigest()
peak = scope["peak"]
marks = json.loads((d/"meter.json").read_text())["marks"]
music, fx, master = [np.fromfile(d/(k+".f32"), "<f4").reshape(-1,2) for k in ("Ambience","SFX","Master")]
result["bursts"] = {}
for mode,gain in [("muted",1),("zero",0),("half",0.5),("restored",1)]:
    label = "burst_"+mode
    events = json.loads((d/(label+".json")).read_text())
    a,b = [p for p,k,l in marks if l==label]
    assert len(events)==12 and sum(e[3] for e in events)==10
    mix = master[a:b]-music[a:b]*10**(-12/20)
    error = peak(mix-fx[a:b]*gain*10**(-6/20))
    assert error < -90 and peak(fx[a:b]) > -40 and peak(fx[b-4410:b]) < -90,(mode,error)
    intervals = np.diff([e[2] for e in events])/1000
    result["bursts"][mode] = dict(interval_ms=[float(intervals.min()),float(intervals.max())],
        ui_pre_master=peak(mix), error=error, fx_peak=peak(fx[a:b]))
print(json.dumps(result,indent=2))
