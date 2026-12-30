"""Compare two Git snapshots using MV61 isolation and MV30 private desktops."""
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

VERSIONS = {"A":"b90cff71155519c512a0c83b149800dec9a4df35",
            "B":"ebd95c0dd83a457da30b822f48e5f7c0c2306cf0"}
ORDER = "ABBA" * 2
SCRIPT = "tests/beta_sprint/mv65_quality03/sample.gd"


def launch(project, base, importing=False):
    profile(base)
    folder = base/"capture"
    folder.mkdir()
    os.environ["MV65_OUT"] = folder.as_posix()
    log = folder/"run.log"
    args = [str(ENGINE),"--path",str(project),"--audio-driver","Dummy","--log-file",str(log)]
    args += ["--headless","--import"] if importing else [
        "--disable-vsync","--rendering-method","forward_plus","--rendering-driver","d3d12",
        "--quit-after","4200","--script","res://"+SCRIPT]
    code = isolated(args,project,240)
    output = log.read_text(encoding="utf8",errors="replace")
    notes = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$",output,re.M)
    receipt = dict(args=args,code=code,notes=notes,log=digest(log))
    write(base/"result.json",receipt)
    require(code==0 and not notes,str(log))
    if not importing:
        require("MV65_DONE" in output,str(log))
        data = read(folder/"samples.json")
        require(data["display"]=="Windows" and data["driver"]=="d3d12" and data["method"]=="forward_plus"
                and Path(data["user_dir"]).resolve().is_relative_to(base/"profile"),"environment")
        receipt.update(samples=digest(folder/"samples.json"),pid=data["pid"])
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
    launch(project,base,True)


if __name__ == "__main__":
    out = Path(sys.argv[1]).resolve()
    require(out.parent==Path("E:/godot/qa") and out.name.startswith("mv65-quality03-"),"output")
    require(digest(ENGINE)==PIN,"engine")
    out.mkdir()
    write(out/"manifest.json",dict(versions=VERSIONS,order=ORDER,engine=PIN,script=digest(ROOT/SCRIPT)))
    for key,sha in VERSIONS.items():
        prepare(out/key,sha)
    for i,key in enumerate(ORDER):
        project = out/key/"project"
        require(digest(project/SCRIPT)==read(out/"manifest.json")["script"],"probe drift")
        launch(project,out/f"{i}{key}")
