"""Replay the existing 10/10 view fixture in the private staged project."""
import os
import sys
from pathlib import Path

sys.dont_write_bytecode = True
from run import ENGINE, HERE, isolated, sha

out = Path(sys.argv[1]).resolve()
assert out.parent == Path("E:/godot/qa") and out.name.startswith("mv63-inter001-")
assert sha(ENGINE) == "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
project = out / "project"
assert (project / "project.godot").is_file()
folder = out / "compact"
folder.mkdir()
for key in ("APPDATA","LOCALAPPDATA","TEMP","TMP"):
    location = folder / "profile" / key
    location.mkdir(parents=True)
    os.environ[key] = str(location)
with (project / "compact.gd").open("xb") as target:
    target.write((HERE.parent / "mv62_inter001/review.gd").read_bytes())
os.environ["ART05"] = folder.as_posix()
for size in ("900x700","1280x720"):
    os.environ["ART_SIZE"] = size
    log = folder / (size+".log")
    args = [str(ENGINE),"--path",str(project),"--audio-driver","Dummy","--fixed-fps","60",
            "--resolution",size,"--script","res://compact.gd","--log-file",str(log)]
    code = isolated(args,project,90)
    data = log.read_text(encoding="utf8")
    print(size,code,data[-150:])
    if code or "ERROR" in data or "SEAL_OK" not in data:
        raise RuntimeError(log)
