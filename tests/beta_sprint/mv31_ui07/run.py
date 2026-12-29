"""Run one private-desktop Shell probe. Use a fresh evidence directory each time."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import runpy
import subprocess
import time

ROOT = Path(__file__).resolve().parents[3]
ENGINE = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
RUNNER = ROOT / "tests/beta_sprint/mv30_space009/run_isolated.py"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode("utf-8").strip()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("evidence", type=Path)
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--previous", action="store_true", help="Run the existing 40-check menu regression")
    args = parser.parse_args()
    out = args.evidence.resolve()
    if out.parent != Path("E:/godot/qa").resolve() or not out.name.startswith("mv31-ui07-"):
        parser.error("Use a new E:/godot/qa/mv31-ui07-* directory")
    if args.previous and args.render:
        parser.error("--previous is headless")
    out.mkdir(exist_ok=False)
    profile = out / "profile"
    profile.mkdir()
    os.environ.update({key: str(profile) for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP")})
    paths = git("-c", "core.quotepath=false", "ls-files", "--cached", "--others", "--exclude-standard", "--",
                "project.godot", "default_bus_layout.tres", "game", "production/ui", "production/art_3d",
                "foundation", "experiments/game_feel_01", "tests/beta_sprint/mv30_ui07",
                "tests/beta_sprint/mv31_ui07", RUNNER.relative_to(ROOT).as_posix()).splitlines()
    sources = {p: digest(ROOT / p) for p in paths}
    cache = {p.relative_to(ROOT).as_posix(): digest(p) for p in (ROOT / ".godot").rglob("*") if p.is_file()}
    (out / "sources.json").write_text(json.dumps(sources, indent=2), encoding="utf-8")
    (out / "cache.json").write_text(json.dumps(cache, indent=2), encoding="utf-8")
    script = "mv30_ui07/test_menu.gd" if args.previous else "mv31_ui07/test_menu.gd"
    cmd = [str(ENGINE), "--path", str(ROOT), "--audio-driver", "Dummy", "--log-file", str(out / "engine.log")]
    cmd += ["--rendering-method", "forward_plus", "--single-window"] if args.render else ["--headless"]
    cmd += ["--script", "res://tests/beta_sprint/" + script, "--", "--evidence=" + out.as_posix()]
    receipt = {"command": cmd, "engine_sha256": digest(ENGINE), "head": git("rev-parse", "HEAD"),
               "changes": git("status", "--porcelain"), "desktop": "private, never switched",
               "os_input": False, "human_qa": "NOT_RUN", "start": time.time()}
    if receipt["engine_sha256"] != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise RuntimeError("Unexpected engine binary")
    receipt["exit"] = runpy.run_path(str(RUNNER))["isolated"](cmd, ROOT, 120)
    receipt["elapsed"] = time.time() - receipt["start"]
    log = (out / "engine.log").read_text(encoding="utf-8")
    receipt["issues"] = [line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line]
    receipt["drift"] = [p for p, sha in (sources | cache).items() if digest(ROOT / p) != sha]
    report = out / "report.json"
    result = json.loads(report.read_text(encoding="utf-8")) if report.exists() else {}
    receipt["checks"] = result.get("checks", 0)
    receipt["failures"] = result.get("failures", ["No report"])
    shots = result.get("captures", [])
    receipt["images"] = len(shots)
    if args.render and (len({c["file"] for c in shots}) != 60
                        or any(digest(out / c["file"]) != c["sha256"] for c in shots)):
        receipt["failures"].append("Missing or changed screenshots")
    ok = (not receipt["exit"] and receipt["checks"] > 0 and not receipt["issues"]
          and not receipt["drift"] and not receipt["failures"])
    receipt["status"] = "PASS" if ok else "FAIL"
    (out / "process.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print(json.dumps(receipt))
    raise SystemExit(0 if ok else 1)


if __name__ == "__main__":
    main()
