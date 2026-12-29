"""Test production key dispatch on a private, never-activated Windows desktop."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from datetime import datetime, timezone

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent / "mv30_space009"))
from run_isolated import isolated

ENGINE = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
PIN = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
BASE = "71b0f75b28e50d39ab7fa0c7bd743f7c4fe93323"
SCRIPT = "tests/beta_sprint/mv34_design13/footer.gd"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode("utf8").strip()


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


def adapt(text, before, after):
    if text.count(before) != 1:
        raise ValueError(before)
    return text.replace(before, after)


def main(out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv34-design13-"):
        raise ValueError("Use a fresh E:/godot/qa/mv34-design13-* directory")
    if digest(ENGINE) != PIN:
        raise ValueError("Expected official 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        location = out / "profile" / key
        location.mkdir(parents=True)
        os.environ[key] = str(location)
    os.environ["MV33_RT01"] = out.as_posix()
    paths = git("ls-files", "-z", "--", "foundation", "game", "prototype", "production",
                "experiments", "tools", "project.godot", "default_bus_layout.tres", "icon.svg",
                "icon.svg.import").strip("\0").split("\0")
    paths.extend([SCRIPT, "tests/beta_sprint/mv33_rt01/keys.gd", "game/levels/mutsumi/batch_01/guidance/context_controls.gd"])
    paths = sorted(set(paths))
    if (ROOT / (SCRIPT + ".uid")).exists():
        paths.append(SCRIPT + ".uid")
    for name in paths:
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, target)
    sources = {name: digest(ROOT / name) for name in paths}
    write(out / "sources.json", sources)
    probe = project / "tests/beta_sprint/mv33_rt01/keys.gd"
    code = probe.read_text(encoding="utf8")
    code = adapt(code, "mv33-rt01-", "mv34-design13-")
    code = adapt(code, "for i in catalog.entries.size():", "for i in 5:")
    probe.write_text(code, encoding="utf8")
    meta_probe = digest(probe)
    meta = dict(test_copy_sha256=meta_probe, base=BASE, execution_head=git("rev-parse", "HEAD"),
                status_before=git("status", "--porcelain", "-uall"),
                engine_sha256=PIN, input="Input.parse_input_event", os_input=False,
                desktop="private Win32 CreateDesktopW", stderr="NOT_CAPTURED_SEPARATELY",
                launchers={p.name: digest(p) for p in [Path(__file__), HERE.parent / "mv30_space009/run_isolated.py"]},
                started=datetime.now(timezone.utc).isoformat())
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy"]
    meta["import_exit"] = isolated(cmd + ["--headless", "--editor", "--import",
                                          "--log-file", str(out / "import.log")], project, 220)
    logs = (out / "import.log").read_text(encoding="utf8", errors="replace")
    meta["import_diagnostics"] = re.findall(r"^.*(?:ERROR:|WARNING:).*$", logs, re.M)
    write(out / "launch.json", meta)
    # The legacy symbol-only SVG can trip ThorVG on editor import. It is unused by PlayHUD.
    if meta["import_exit"] or any("icons_source.svg" not in line and "ImageLoaderSVG:" not in line
                                  for line in meta["import_diagnostics"]):
        raise RuntimeError("Unexpected import diagnostics")
    imported = {name: digest(project / name) for name in paths}
    meta["import_changes"] = [p for p in paths if sources[p] != imported[p] and p != "tests/beta_sprint/mv33_rt01/keys.gd"]
    if any(not p.endswith(".import") for p in meta["import_changes"]):
        raise RuntimeError("Source changed during isolated editor import")
    args = cmd + ["--windowed", "--resolution", "1280x900", "--rendering-method", "forward_plus",
                  "--rendering-driver", "d3d12", "--max-fps", "60", "--quit-after", "30000",
                  "--log-file", str(out / "run.log"), "--script", "res://" + SCRIPT]
    meta["args"] = args
    write(out / "launch.json", meta)
    code = isolated(args, project, 540)
    report_path = out / "report.json"
    report = json.loads(report_path.read_text(encoding="utf8")) if report_path.exists() else {}
    logs = (out / "run.log").read_text(encoding="utf8", errors="replace")
    diagnostics = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", logs, re.M)
    drift = [p for p in paths if digest(ROOT / p) != sources[p] or digest(project / p) != imported[p]]
    save = Path(report.get("save", "")).resolve()
    ok = (code == 0 and not diagnostics and not drift and report.get("checks", 0) > 0
          and report.get("failures") == [] and report.get("doubles") == []
          and report.get("levels") == 5 and report.get("pid") and report.get("frames")
          and report.get("display") == "Windows" and report.get("driver") == "d3d12"
          and report.get("renderer") == "forward_plus" and save.is_relative_to(out / "profile")
          and save.is_file() and digest(save) == report["save_sha256"]
          and all(digest(out / frame["file"]) == frame["sha256"] for frame in report["frames"]))
    meta.update(exit_code=code, pid=report.get("pid"), diagnostics=diagnostics, source_drift=drift,
                checks=report.get("checks"), failures=report.get("failures"), passed=bool(ok),
                report_sha256=digest(report_path) if report else None, finished=datetime.now(timezone.utc).isoformat())
    write(out / "process.json", meta)
    print(json.dumps(meta, ensure_ascii=False))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main(Path(sys.argv[1]).resolve()))
