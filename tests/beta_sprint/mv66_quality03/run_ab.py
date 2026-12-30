"""Compare two marker layout scripts using MV61 isolation and MV30 private desktops."""
import os
import re
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "mv61_quality03"))
from run import ENGINE, PIN, ROOT, digest, isolated, profile, read, require, write

BASE = "0db43bf0089734865a52a9d3d8cf25e537ee2409"
TARGET = "game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd"
ORDER = "ABBA"*2
SCRIPT = "tests/beta_sprint/mv66_quality03/sample.gd"


def launch(project, base, importing=False):
    profile(base)
    folder = base/"capture"
    folder.mkdir()
    os.environ["ART05"] = folder.as_posix()
    log = folder/"run.log"
    args = [str(ENGINE),"--path",str(project),"--audio-driver","Dummy","--log-file",str(log)]
    args += ["--headless","--import"] if importing else [
        "--disable-vsync","--rendering-method","forward_plus","--rendering-driver","d3d12",
        "--quit-after","16000","--script","res://"+SCRIPT]
    if not importing and os.environ["MV66_MODE"]=="visual":
        args += ["--fixed-fps","60"]
    code = isolated(args,project,240)
    output = log.read_text(encoding="utf8",errors="replace")
    notes = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$",output,re.M)
    receipt = dict(args=args,code=code,notes=notes,log=digest(log))
    write(base/"result.json",receipt)
    require(code==0 and not notes,str(log))
    if not importing:
        require("AUDIT_DONE" in output,str(log))
        data = read(folder/"shots.json")
        require(data["display"]=="Windows" and data["driver"]=="d3d12" and data["method"]=="forward_plus"
                and Path(data["user_dir"]).resolve().is_relative_to(base/"profile"),"environment")
        receipt.update(samples=digest(folder/"shots.json"),pid=data["pid"])
        write(base/"result.json",receipt)
    print(base.name,"ok",flush=True)


def prepare(base, sha):
    project = base/"project"
    project.mkdir(parents=True)
    with subprocess.Popen(["git","archive",sha,"game","foundation","experiments","prototype","production",
                           "tools","project.godot","default_bus_layout.tres","icon.svg","icon.svg.import"],
                          cwd=ROOT,stdout=subprocess.PIPE) as proc:
        with tarfile.open(fileobj=proc.stdout,mode="r|") as archive:
            for item in archive:
                if item.name in ("production/ui/beta_shell_01/icons_source.svg",
                                 "production/ui/beta_shell_01/icons_source.svg.import"):
                    continue
                if item.isfile():
                    archive.extract(item,project,filter="data")
        require(proc.wait()==0,"git archive")
    (project/SCRIPT).parent.mkdir(parents=True)
    shutil.copyfile(ROOT/SCRIPT,project/SCRIPT)
    audit = "tests/beta_sprint/mv48_art05/audit.gd"
    (project/audit).parent.mkdir(parents=True)
    shutil.copyfile(ROOT/audit,project/audit)
    launch(project,base,True)


if __name__ == "__main__":
    out = Path(sys.argv[1]).resolve()
    require(out.parent==Path("E:/godot/qa") and out.name.startswith("mv66-quality03-"),"output")
    require(digest(ENGINE)==PIN,"engine")
    project = out/"base"/"project"
    if sys.argv[2]=="base":
        out.mkdir()
        prepare(out/"base",BASE)
        shutil.copyfile(project/TARGET,out/"original.gd")
        os.environ["MV66_MODE"]="visual"
        launch(project,out/"ref")
    else:
        require(sys.argv[2]=="compare" and digest(project/SCRIPT)==digest(ROOT/SCRIPT),"probe")
        require(not (out/"candidate.gd").exists(),"use a fresh evidence folder")
        require(digest(project/TARGET)==digest(out/"original.gd"),"reference drift")
        shutil.copyfile(ROOT/TARGET,out/"candidate.gd")
        files = {"A":out/"original.gd","B":out/"candidate.gd"}
        write(out/"manifest.json",dict(base=BASE,order=ORDER,engine=PIN,probe=digest(ROOT/SCRIPT),
             sources={k:digest(v) for k,v in files.items()}))
        for i,key in enumerate(ORDER+"B"):
            visual = i==len(ORDER)
            os.environ["MV66_MODE"]="visual" if visual else "bench"
            shutil.copyfile(files[key],project/TARGET)
            launch(project,out/("new" if visual else f"{i}{key}"))
