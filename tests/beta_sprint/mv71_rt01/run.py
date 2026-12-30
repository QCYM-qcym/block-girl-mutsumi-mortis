"""Pinned Godot headless benchmark on isolated Windows desktop and disposable profile."""
from pathlib import Path
import json
import os
import shutil
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from mv65_rt01.run import ENGINE, PIN, ROOT, execute, git, sha, write

SCRIPT = HERE.relative_to(ROOT).as_posix() + "/shift.gd"
SLOT = "user://mv71_rt01/temporary.json"


def run(out, repeats, order):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv71-rt01-") or sha(ENGINE) != PIN:
        raise ValueError("Use official Godot 4.7.2 and a fresh E:/godot/qa/mv71-rt01-* directory")
    if not 1 <= repeats <= 12:
        raise ValueError("Expected 1 to 12 repeats")
    if order not in ("forward", "reverse"):
        raise ValueError("Use forward or reverse")
    out.mkdir(exist_ok=False)
    project = out / "project"
    for var in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = out / "profile" / var
        folder.mkdir(parents=True)
        os.environ[var] = str(folder)
    os.environ.update(MV71_OUT=out.as_posix(), MV71_N=str(repeats), MV71_ORDER=order)
    files = git("ls-files", "-z", "--", "project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import",
                "game", "foundation", "prototype", "experiments", "production", "tools").rstrip("\0").split("\0")
    files.append(SCRIPT)
    files.append(SCRIPT + ".uid")
    sources = {p: sha(ROOT / p) for p in files}
    for path in files:
        target = project / path
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, target)
    write(out / "sources.json", sources)
    cmd = [str(ENGINE), "--headless", "--path", str(project), "--audio-driver", "Dummy"]
    execute(cmd, out, "import", ["--import"])
    result = execute(cmd, out, "bench", ["--fixed-fps", "60", "--quit-after", "30000",
                                         "--script", "res://" + SCRIPT, "--", "--shell-save=" + SLOT])
    report = json.loads((out / "report.json").read_text(encoding="utf8"))
    save = Path(report["save"]).resolve()
    if (not save.is_relative_to(out / "profile") or not save.is_file() or report["display"] != "headless"
            or report["failures"] or report["checks"] != result["checks"]
            or len(report["rows"]) != repeats * 3 or any(sha(ROOT / p) != h or sha(project / p) != h for p, h in sources.items())):
        raise RuntimeError("Evidence or source identity mismatch")
    receipt = dict(head=git("rev-parse", "HEAD"), engine=PIN, script=sources[SCRIPT], runner=sha(Path(__file__)),
                   sources=sha(out / "sources.json"), report=sha(out / "report.json"), checks=report["checks"],
                   order=order, repeats=repeats, private_desktop=True, external_input=False,
                   save="temporary", fixed_fps=60, audio="Dummy",
                   stderr="NOT_CAPTURED_SEPARATELY", human_qa="NOT_RUN")
    write(out / "receipt.json", receipt)
    print(receipt)


if __name__ == "__main__":
    run(Path(sys.argv[1]).resolve(), int(sys.argv[2]) if len(sys.argv) > 2 else 6,
        sys.argv[3] if len(sys.argv) > 3 else "forward")
