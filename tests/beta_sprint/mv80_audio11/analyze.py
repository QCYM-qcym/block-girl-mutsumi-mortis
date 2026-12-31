"""Use the MV79 stereo thresholds and check every result playback identity."""
import json
import sys
from pathlib import Path
import importlib.util
import hashlib

spec=importlib.util.spec_from_file_location("meter79",Path(__file__).resolve().parents[1]/"mv79_audio11/analyze.py")
meter=importlib.util.module_from_spec(spec)
spec.loader.exec_module(meter)


def report(folder):
    def read(name):
        return json.loads((folder/(name+".json")).read_text(encoding="utf8"))
    run=read("process")
    audit=read("audit")
    assert run["finished"] and not any(run[k] for k in ("code","diagnostics","failures","findings"))
    mode=audit["stage"]
    if mode=="standard":
        data=meter.analyze(folder)
        for r in data["rows"]:
            assert r["last_tail"] and r["release"]<1400 and r["peak"]<0
            assert r["max_active"]==(2 if r["target"]=="menu" else 3)
    else:
        assert run["goals"]==1 and audit["trace"][-1]["label"]=="before_quit"
        data=dict(folder=folder.name,process=run,before_quit=audit["trace"][-1]["shell"])
    data["mode"]=mode
    data["sha256"]={}
    for name in ("game/feel/audio/audio_director.gd","game/shell/game_feel_host.gd","game/shell/game_feel_shell.gd"):
        source=(folder/"project"/name).read_bytes()
        assert source==(Path(__file__).resolve().parents[3]/name).read_bytes()
        data["sha256"][name]=hashlib.sha256(source).hexdigest()
    return data


if __name__=="__main__":
    print(json.dumps([report(Path(d)) for d in sys.argv[1:]],indent=2))
