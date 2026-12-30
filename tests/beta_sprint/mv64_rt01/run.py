"""Graphical chapter-one probe on a private Windows desktop, with fresh imports and save."""
import json
import os
from pathlib import Path
import shutil
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / s) for s in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated

SCRIPT = HERE.relative_to(ROOT).as_posix() + "/probe.gd"
SLOT = "user://mv64_rt01/test.json"
PIN = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"


def main(out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv64-rt01-") or sha(ENGINE) != PIN:
        raise ValueError("Expected a new E:/godot/qa/mv64-rt01-* directory and official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    for var in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = out / "profile" / var
        folder.mkdir(parents=True)
        os.environ[var] = str(folder)
    os.environ["MV64_RT01"] = out.as_posix()
    files = git("ls-files", "-z", "--", "project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import",
                "game", "foundation", "prototype", "experiments", "production", "tools").rstrip("\0").split("\0")
    files.append(SCRIPT)
    if (ROOT / (SCRIPT + ".uid")).exists():
        files.append(SCRIPT + ".uid")
    sources = {name: sha(ROOT / name) for name in files}
    for name in files:
        (project / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, project / name)
    write(out / "sources.json", sources)
    meta = dict(head=git("rev-parse", "HEAD"), engine=sha(ENGINE), runner=sha(Path(__file__)), probe=sources[SCRIPT],
                desktop="private CreateDesktopW", os_input=False, stderr="NOT_CAPTURED_SEPARATELY",
                human_qa="NOT_RUN", save_fixture="fresh slot with L01-L05 unlocked")
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy"]
    meta["import_exit"] = isolated(cmd + ["--headless", "--import", "--log-file", str(out / "import.log")],
                                   project, 220)
    meta["import_diagnostics"] = diagnostics(out / "import.log")
    imported = {name: sha(project / name) for name in files}
    meta["import_changes"] = [p for p in files if imported[p] != sources[p]]
    write(out / "process.json", meta)
    # The archived SVG symbol source can fail a cold ThorVG import. It is not a HUD icon.
    sheet = "production/ui/beta_shell_01/icons_source.svg"
    known = ["ERROR: ImageLoaderSVG: Couldn't set target on ThorVG canvas, error code 1.",
             f"ERROR: Error loading image: 'res://{sheet}'.", f"ERROR: Error importing 'res://{sheet}'."]
    if (meta["import_exit"] or meta["import_diagnostics"] not in ([], known)
            or meta["import_changes"] not in ([], [sheet + ".import"])):
        raise RuntimeError(out / "import.log")
    args = cmd + ["--windowed", "--resolution", "960x720", "--rendering-method", "forward_plus",
                  "--rendering-driver", "d3d12", "--fixed-fps", "60", "--disable-vsync", "--single-window",
                  "--quit-after", "12000", "--log-file", str(out / "run.log"), "--script", "res://" + SCRIPT,
                  "--", "--shell-save=" + SLOT]
    code = isolated(args, project, 240)
    report = out / "report.json"
    data = json.loads(report.read_text(encoding="utf8")) if report.is_file() else {}
    issues = diagnostics(out / "run.log")
    drift = [p for p in files if sha(ROOT / p) != sources[p] or sha(project / p) != imported[p]]
    save = Path(data.get("save", "")).resolve()
    ok = (code == 0 and not issues and not drift and data.get("checks", 0) > 0 and data["failures"] == []
          and data["display"] == "Windows" and data["driver"] == "d3d12" and data["renderer"] == "forward_plus"
          and data["levels"] == 5 and data["doubles"] == [] and data["pid"]
          and save.is_relative_to(out / "profile") and save.is_file() and sha(save) == data["save_sha256"]
          and len(data["attempts"]) == 19 and len(data["images"]) == 22
          and all(sha(out / f) == h for f, h in data["images"].items()))
    meta.update(exit_code=code, pid=data.get("pid"), diagnostics=issues, drift=drift, checks=data.get("checks"),
                failures=data.get("failures"), passed=bool(ok), report=sha(report) if report.exists() else None)
    write(out / "process.json", meta)
    print(json.dumps(meta, ensure_ascii=False))
    return 0 if ok else 1


def diagnostics(path):
    return [s for s in path.read_text(encoding="utf8").splitlines() if "ERROR:" in s or "WARNING:" in s]


if __name__ == "__main__":
    raise SystemExit(main(Path(sys.argv[1]).resolve()))
