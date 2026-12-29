"""Isolated graphical check of S03 and S05, using the existing private desktop launcher."""
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent / "mv30_space009"))
from run_isolated import isolated

ENGINE = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
PIN = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
SCRIPT = "tests/beta_sprint/mv41_rt01/contact.gd"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode("utf8").strip()


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


def diagnostics(path):
    return re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", path.read_text(encoding="utf8"), re.M)


def main(out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv41-rt01-") or digest(ENGINE) != PIN:
        raise ValueError("Require pinned Godot 4.7.2 and new E:/godot/qa/mv41-rt01-*")
    out.mkdir(exist_ok=False)
    project = out / "project"
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        location = out / "profile" / key
        location.mkdir(parents=True)
        os.environ[key] = str(location)
    files = git("ls-files", "-z", "--", "foundation", "game", "prototype", "experiments", "production",
                "tools", "project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import")
    paths = files.rstrip("\0").split("\0") + [SCRIPT]
    if (ROOT / (SCRIPT + ".uid")).is_file():
        paths.append(SCRIPT + ".uid")
    for name in paths:
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, target)
    sources = {name: digest(ROOT / name) for name in paths}
    write(out / "sources.json", sources)
    meta = dict(head=git("rev-parse", "HEAD"), status=git("status", "--porcelain", "-uall"),
                engine_sha256=PIN, launcher=digest(Path(__file__)), probe=sources[SCRIPT],
                desktop="private CreateDesktopW", external_input=False, stderr="NOT_CAPTURED_SEPARATELY",
                started=datetime.now(timezone.utc).isoformat())
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy"]
    meta["import_exit"] = isolated(cmd + ["--headless", "--import", "--log-file", str(out / "import.log")],
                                   project, 220)
    meta["import_diagnostics"] = diagnostics(out / "import.log")
    imported = {name: digest(project / name) for name in paths}
    changes = meta["import_changes"] = [p for p in paths if sources[p] != imported[p]]
    write(out / "launch.json", meta)
    # The unused symbol sheet can produce ThorVG diagnostics on editor import only.
    if (meta["import_exit"] or any(not p.endswith(".import") for p in changes)
            or any("icons_source.svg" not in line and "ImageLoaderSVG:" not in line
                   for line in meta["import_diagnostics"])):
        raise RuntimeError(out / "import.log")
    first_samples = None
    for size in ("960x720", "1280x900"):
        dest = out / size
        dest.mkdir()
        os.environ["MV41_RT01"] = dest.as_posix()
        log = dest / "run.log"
        args = cmd + ["--windowed", "--resolution", size, "--rendering-method", "forward_plus",
                      "--rendering-driver", "d3d12", "--max-fps", "60", "--quit-after", "12000",
                      "--log-file", str(log), "--script", "res://" + SCRIPT]
        code = isolated(args, project, 240)
        report = dest / "report.json"
        data = json.loads(report.read_text(encoding="utf8")) if report.exists() else {}
        problems = diagnostics(log)
        drift = [p for p in paths if digest(ROOT / p) != sources[p] or digest(project / p) != imported[p]]
        ok = (code == 0 and not problems and not drift and data.get("checks", 0) > 0
              and data["failures"] == [] and data["doubles"] == [] and data["pid"]
              and data["display"] == "Windows" and data["driver"] == "d3d12" and data["renderer"] == "forward_plus"
              and len(data["saves"]) == 2 and all(Path(p).is_relative_to(out / "profile") and digest(Path(p)) == h
                                                  for p, h in data["saves"].items())
              and data["images"] and all(digest(dest / p) == h for p, h in data["images"].items()))
        result = dict(size=size, exit=code, pid=data.get("pid"), diagnostics=problems, drift=drift,
                      checks=data.get("checks"), failures=data.get("failures"), passed=bool(ok),
                      report=digest(report) if report.exists() else None, finished=datetime.now(timezone.utc).isoformat())
        write(dest / "receipt.json", result)
        print(json.dumps(result, ensure_ascii=False), flush=True)
        if not ok:
            raise RuntimeError(log)
        if first_samples is not None and data["samples"] != first_samples:
            raise RuntimeError("Contact, marker, state or HUD differed across resolutions")
        first_samples = data["samples"]


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
