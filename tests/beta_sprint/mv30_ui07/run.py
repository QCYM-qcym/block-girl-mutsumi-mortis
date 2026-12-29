"""Owned UI process only; fresh external evidence and no operating-system input."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

parser = argparse.ArgumentParser()
parser.add_argument("evidence", type=Path)
parser.add_argument("--render", action="store_true")
parser.add_argument("--renderer", choices=["forward_plus", "gl_compatibility"], default="forward_plus")
parser.add_argument("--engine", type=Path, default=Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe"))
args = parser.parse_args()
root = Path(__file__).resolve().parents[3]
out = args.evidence.resolve()
if out.parent != Path("E:/godot/qa").resolve() or not out.name.startswith("mv30-ui07-"):
    raise SystemExit("Use fresh E:/godot/qa/mv30-ui07-* evidence")
out.mkdir(parents=True, exist_ok=False)
profile = out / "profile"
profile.mkdir()
env = os.environ.copy()
env.update(APPDATA=str(profile), LOCALAPPDATA=str(profile), TEMP=str(profile), TMP=str(profile))
scope = ["project.godot", "default_bus_layout.tres", "game/shell", "game/feel/ui",
         "production/ui", "production/art_3d/BG_CH_WAKABA_CUBE_001", "production/art_3d/BG_CH_MORTIS_CUBE_001",
         "game/levels/mutsumi", "tests/beta_sprint/mv30_ui07"]
paths = subprocess.check_output(["git", "ls-files", "--cached", "--others", "--exclude-standard", "--", *scope], cwd=root).decode().splitlines()
digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
sources = {p: digest(root / p) for p in sorted(set(paths))}
(out / "SOURCE_SHA256.json").write_text(json.dumps(sources, indent=2), encoding="utf-8")
cache = {p.relative_to(root).as_posix(): digest(p) for p in (root / ".godot/imported").glob("*") if p.is_file()}
(out / "CACHE_SHA256.json").write_text(json.dumps(cache, indent=2), encoding="utf-8")
script = "capture.gd" if args.render else "test_menu.gd"
command = [str(args.engine), "--path", str(root)]
command += ["--rendering-method", args.renderer, "--audio-driver", "Dummy", "--position", "30000,30000", "--minimized", "--resolution", "1280x720", "--single-window"] if args.render else ["--headless"]
command += ["--script", "res://tests/beta_sprint/mv30_ui07/" + script, "--", "--evidence=" + out.as_posix()]
startup = subprocess.STARTUPINFO()
startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
report = {"args": command, "engine_sha256": digest(args.engine), "head": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root).decode().strip(),
          "dirty": subprocess.check_output(["git", "status", "--porcelain"], cwd=root).decode().splitlines(),
          "source_files": len(sources), "cache_files": len(cache), "human_qa": "NOT_RUN", "external_os_input": "NOT_USED", "started": time.time()}
with (out / "stdout.log").open("wb") as stdout, (out / "stderr.log").open("wb") as stderr:
    process = subprocess.Popen(command, cwd=root, env=env, stdout=stdout, stderr=stderr, startupinfo=startup)
    report["pid"] = process.pid
    (out / "RUNNING.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    try:
        report["exit"] = process.wait(timeout=120)
    except subprocess.TimeoutExpired:
        process.kill(); process.wait()
        report["exit"] = "TIMEOUT_OWNED_PID_ONLY"
report["elapsed"] = time.time() - report["started"]
report["stderr_bytes"] = (out / "stderr.log").stat().st_size
report["source_drift"] = [p for p, value in sources.items() if digest(root / p) != value]
case_path = out / "report.json"
case = json.loads(case_path.read_text(encoding="utf-8")) if case_path.exists() else {}
report["checks"] = case.get("checks", 0)
report["failures"] = case.get("failures", ["Case report missing"])
if args.render:
    report["isolation_verified"] = (case.get("unfocusable") is True and case.get("external_input") == "DISABLED"
                                    and len(case.get("captures", [])) == 38
                                    and all(c.get("unfocusable") is True and c.get("gui_input_disabled") is True and c.get("position") == "(30000, 30000)" for c in case["captures"]))
    if not report["isolation_verified"]:
        report["failures"].append("Render Window isolation not verified")
report["status"] = "PASS" if report["exit"] == 0 and report["stderr_bytes"] == 0 and not report["source_drift"] and report["checks"] > 0 and not report["failures"] else "FAIL"
(out / "PROCESS.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps({k: report[k] for k in ["status", "checks", "failures", "pid", "exit", "stderr_bytes", "source_files", "source_drift"]}, ensure_ascii=False))
sys.exit(0 if report["status"] == "PASS" else 1)
