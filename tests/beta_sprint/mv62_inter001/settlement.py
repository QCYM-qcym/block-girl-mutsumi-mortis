# Adapted from mv47_quality03 with a settled-frame check.
"""Adapted from mv45_quality03/run.py. Check settlement retries via the production Shell on a private, never-activated Windows desktop."""
import hashlib
import threading
from concurrent.futures import ThreadPoolExecutor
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
BASE = "4079e7833f0239fb4df04bc45f80dcad473f3afc"
SCRIPT = "tests/beta_sprint/mv62_inter001/settlement.gd"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode("utf8").strip()


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


def lock_primary(out, stop):
    # Windows CRT read handles share reads/writes but deny delete/rename.
    # Never open a supplied path outside this fresh profile.
    locks = []
    for i in range(1, 5):
        request = out / f"{i}.lock"
        release = out / f"{i}.release"
        while not request.exists() or not request.stat().st_size:
            if stop.wait(0.01):
                return locks
        path = Path(request.read_text(encoding="utf8")).resolve()
        if not path.is_relative_to(out / "profile/APPDATA") or path.parts[-2:] != ("mv62_inter001", "slot.json"):
            raise ValueError("invalid private primary")
        with path.open("rb") as handle:
            before = hashlib.file_digest(handle, "sha256").hexdigest()
            request.with_suffix(".lock.ack").touch()
            while not release.exists():
                if stop.wait(0.01):
                    return locks
            locks.append(dict(path=str(path), before=before, unchanged=digest(path) == before))
        release.with_suffix(".release.ack").touch()
    return locks


def main(out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv62-inter001-"):
        raise ValueError("Use a fresh E:/godot/qa/mv62-inter001-* directory")
    if digest(ENGINE) != PIN:
        raise ValueError("Expected official 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        location = out / "profile" / key
        location.mkdir(parents=True)
        os.environ[key] = str(location)
    os.environ["MV62_QUALITY03"] = out.as_posix()
    paths = git("ls-files", "-z", "--", "foundation", "game", "prototype", "production",
                "experiments", "tools", "project.godot", "default_bus_layout.tres", "icon.svg",
                "icon.svg.import").strip("\0").split("\0")
    paths.extend([SCRIPT, "tests/beta_sprint/spatial_formal/shell_lifecycle.gd", "tests/playtest/test_batch_01_runtime.gd", "tests/beta_sprint/shell_batch_02/delivered_routes.json"])
    if (ROOT / (SCRIPT + ".uid")).exists():
        paths.append(SCRIPT + ".uid")
    for name in paths:
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, target)
    sources = {name: digest(ROOT / name) for name in paths}
    write(out / "sources.json", sources)
    meta = dict(base=BASE, execution_head=git("rev-parse", "HEAD"),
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
    meta["import_changes"] = [p for p in paths if sources[p] != imported[p]]
    if any(not p.endswith(".import") for p in meta["import_changes"]):
        raise RuntimeError("Source changed during isolated editor import")
    args = cmd + ["--windowed", "--resolution", "1280x900", "--rendering-method", "forward_plus",
                  "--rendering-driver", "d3d12", "--disable-vsync", "--fixed-fps", "60", "--quit-after", "30000",
                  "--log-file", str(out / "run.log"), "--script", "res://" + SCRIPT]
    meta["args"] = args
    write(out / "launch.json", meta)
    os.environ["MV62_COLD"] = "no"
    stop = threading.Event()
    with ThreadPoolExecutor(max_workers=1) as pool:
        watcher = pool.submit(lock_primary, out, stop)
        try:
            code = isolated(args, project, 300)
        finally:
            stop.set()
        meta["locks"] = watcher.result()
    report_path = out / "report.json"
    report = json.loads(report_path.read_text(encoding="utf8")) if report_path.exists() else {}
    logs = (out / "run.log").read_text(encoding="utf8", errors="replace")
    diagnostics = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", logs, re.M)
    drift = [p for p in paths if digest(ROOT / p) != sources[p] or digest(project / p) != imported[p]]
    save = Path(report.get("save", "")).resolve()
    ok = (code == 0 and not drift and report.get("checks", 0) > 0
          and report.get("failures") == [] and len(report["rows"]) == 12 and len(report["frames"]) == 12
          and len(meta["locks"]) == 4 and all(row["unchanged"] for row in meta["locks"])
          and len(report["goals"]) == 13 and all(g["real_goal"] for g in report["goals"])
          and report.get("display") == "Windows" and report.get("driver") == "d3d12"
          and report.get("renderer") == "forward_plus" and save.is_relative_to(out / "profile")
          and save.is_file() and digest(save) == report["save_sha256"]
          and all(digest(out / frame["file"]) == frame["sha256"] for frame in report["frames"]))
    if code == 0 and len(report.get("rows", [])) == 12 and save.is_relative_to(out / "profile"):
        os.environ["MV62_COLD"] = "yes"
        os.environ["MV62_HANDOFF"] = report["save_sha256"]
        cold_args = args.copy()
        cold_args[cold_args.index("--log-file")+1] = str(out / "cold.log")
        meta["cold_exit"] = isolated(cold_args, project, 90)
        cold = json.loads((out / "cold.json").read_text(encoding="utf8"))
        meta["cold_diagnostics"] = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", (out / "cold.log").read_text(encoding="utf8"), re.M)
        ok = ok and not meta["cold_exit"] and not meta["cold_diagnostics"] and cold["checks"] >= 6 and not cold["failures"] and cold["pid"] != report["pid"] and cold["progress"] == report["progress"]
    else:
        ok = False
    meta["settlement_checks_passed"] = bool(ok)
    ok = ok and not diagnostics
    meta.update(exit_code=code, pid=report.get("pid"), diagnostics=diagnostics, source_drift=drift,
                checks=report.get("checks"), failures=report.get("failures"), passed=bool(ok),
                report_sha256=digest(report_path) if report else None, finished=datetime.now(timezone.utc).isoformat())
    write(out / "process.json", meta)
    print(json.dumps(meta, ensure_ascii=False))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main(Path(sys.argv[1]).resolve()))
