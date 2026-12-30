"""Read isolated MV75 captures with the existing MV70/MV73 metrics."""
import importlib.util
import json
import sys
from pathlib import Path
import numpy as np


def metrics(name):
    spec = importlib.util.spec_from_file_location(name,Path(__file__).resolve().parents[1]/name/"analyze.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read(folder, name):
    return json.loads((folder/(name+".json")).read_text(encoding="utf8"))


def buses(folder):
    def bus(name):
        return np.fromfile(folder/(name+".f32"),"<f4").reshape(-1,2)
    return bus("Master"),bus("Ambience")*10**(-12/20),bus("SFX")*10**(-6/20)


def rms(x):
    return round(float(10*np.log10(np.mean(x*x))),2)


def campaign(folder):
    data = metrics("mv73_audio11").analyze(folder)
    master,music,fx = buses(folder)
    levels = []
    for i,key,label,*_ in read(folder,"meter")["marks"]:
        if key=="enter":
            levels.append(dict(level=label))
        elif key=="spawn":
            spawn=i
        elif key=="goal":
            a = slice(spawn,i)
            b = slice(i,i+44100)
            levels[-1].update(explore_music=rms(music[a]),explore_fx=rms(fx[a]),
                              goal_music=rms(music[b]),goal_fx=rms(fx[b]),
                              goal_peak=round(float(20*np.log10(abs(master[b]).max())),2))
    assert len(levels)==10 and all("goal_peak" in row for row in levels)
    data["levels"]=levels
    return data


def lab(folder):
    run=read(folder,"process")
    rows=read(folder,"volume")
    assert len(rows)==35 and not run["code"] and not run["diagnostics"]
    assert "LAB_PASS" in (folder/"run.log").read_text(encoding="utf8",errors="replace")
    master,music,fx=buses(folder)
    p=read(folder,"meter")["marks"][0][0]+66
    cue=metrics("mv73_audio11").shift
    y=(master[p:p+len(cue),0]-music[p:p+len(cue),0]).astype(float)
    error=round(float(20*np.log10((y@cue)/(cue@cue))),3)
    assert abs(error)<0.05
    return dict(name=folder.name,settings_rows=rows,restored_shift_error_db=error)


if __name__=="__main__":
    full,edge,volume=map(Path,sys.argv[1:])
    assert len({(d/"director.sha256").read_text() for d in (full,edge,volume)})==1
    print(json.dumps(dict(campaign=campaign(full),replay=metrics("mv70_audio11").analyze(edge),
                          volume=lab(volume)),indent=2))
