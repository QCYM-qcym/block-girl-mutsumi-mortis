"""Run existing probes with temporary QA paths. Only staged copies are adapted."""
from pathlib import Path
import subprocess
import sys

here = Path(__file__).resolve().parent
out = Path(sys.argv[1]).resolve()
if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv73-inter001-"):
    raise ValueError(out)
out.mkdir()
suite = here.parent / "mv72_inter001"
staged = out / "runner"
staged.mkdir()
for name in ("run.py", "probe.gd"):
    source = (suite / name).read_text("utf8").replace("mv72-inter001-", "mv73-inter001-")
    if name == "probe.gd":
        # Allow the existing spring to finish instead of expecting a hard reset.
        source = source.replace('record("surface",45,', 'record("surface",100,')
    if name == "run.py":
        source = source.replace("HERE = Path(__file__).resolve().parent", f"HERE = Path({suite.as_posix()!r})")
        source = source.replace("shutil.copyfile(ROOT / path, dest)", """if path == SUITE + '/probe.gd':
            shutil.copyfile(Path(__file__).with_name('probe.gd'), dest)
            sources[path] = sha(dest)
        else:
            shutil.copyfile(ROOT / path, dest)""")
    (staged / name).write_text(source,"utf8")
target = out.with_name(out.name + "-frames")
subprocess.run([sys.executable, "-B", staged/"run.py", target], check=True)
subprocess.run([sys.executable, "-B", suite/"analyze.py", target], check=True)
subprocess.run([sys.executable, "-B", here/"verify.py", target], check=True)
