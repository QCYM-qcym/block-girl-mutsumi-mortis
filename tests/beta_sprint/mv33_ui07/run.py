"""Owner 07. Private Godot profiles, Windows desktops and shell screenshots."""
import argparse
import json
import os
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE.parent / x) for x in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated


def run(out, mode):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv33-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv33-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    for name in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = out / "profile" / name
        path.mkdir(parents=True)
        os.environ[name] = str(path)
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard", "--",
                "project.godot", "default_bus_layout.tres", "game", "foundation", "production", "experiments",
                "prototype", "tests/playtest/test_batch_01_runtime.gd", "tests/beta_sprint/spatial_formal",
                "tests/beta_sprint/shell_batch_02/delivered_routes.json", "tests/beta_sprint/mv30_quality03",
                "tests/beta_sprint/mv30_space009/run_isolated.py", "tests/beta_sprint/mv30_ui07",
                "tests/beta_sprint/mv31_ui07", "tests/beta_sprint/mv33_ui07").splitlines()
    sources = {p: sha(ROOT / p) for p in paths}
    write(out / "sources.json", sources)
    cache = {p.relative_to(ROOT).as_posix(): sha(p) for p in (ROOT / ".godot").rglob("*") if p.is_file()}
    write(out / "cache.json", cache)
    meta = {"head": git("rev-parse", "HEAD"), "changes": git("status", "--porcelain"),
            "engine_sha256": sha(ENGINE), "desktop": "private, never switched", "human_qa": "NOT_RUN",
            "os_input": False, "stderr": "NOT_CAPTURED", "sources": len(sources)}
    previous = None
    stages = ["fresh", "continue", "cold"] if mode == "campaign" else [mode]
    scripts = {"previous": "mv30_ui07/test_menu.gd", "navigation": "mv31_ui07/test_menu.gd",
               "cases": "mv33_ui07/cases.gd", "campaign": "mv33_ui07/campaign.gd"}
    for stage in stages:
        folder = out / stage
        folder.mkdir()
        os.environ["MV33_STAGE"] = stage
        os.environ["MV33_OUT"] = str(folder)
        command = [str(ENGINE), "--path", str(ROOT), "--audio-driver", "Dummy", "--log-file", str(folder / "run.log")]
        command += ["--rendering-method", "forward_plus", "--single-window"] if mode == "campaign" else ["--headless"]
        command += ["--script", "res://tests/beta_sprint/" + scripts[mode], "--", "--evidence=" + folder.as_posix()]
        code = isolated(command, ROOT, 300)
        log = (folder / "run.log").read_text(encoding="utf-8", errors="replace")
        data = folder / "report.json"
        report = json.loads(data.read_text(encoding="utf-8")) if data.exists() else {}
        issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
        if code or not report.get("checks") or report.get("failures") != []:
            issues.append("exit code or assertion report")
        if any(sha(ROOT / p) != digest for p, digest in (sources | cache).items()):
            issues.append("source drift")
        if mode == "campaign" and report:
            save = Path(report["save"]).resolve()
            if not save.is_relative_to(out / "profile") or sha(save) != report["end_sha"]:
                issues.append("isolated save")
            if previous and (report["boot_sha"] != previous["end_sha"] or report["pid"] == previous["pid"]
                             or report["loaded"] != previous["progress"]):
                issues.append("cold progress mismatch")
            if not report["shots"] or any(sha(folder / s["name"]) != s["sha256"] for s in report["shots"]):
                issues.append("capture integrity")
            if "Forward+" not in log or "4.7.2.stable" not in log:
                issues.append("engine or renderer")
            previous = report
        write(folder / "process.json", dict(meta, args=command, exit=code, issues=issues,
                                            status="FAIL" if issues else "PASS"))
        print(stage, code, report.get("checks"), len(report.get("shots", [])), issues[:10], flush=True)
        if issues:
            return 1
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("mode", choices=["cases", "campaign", "previous", "navigation"])
    args = parser.parse_args()
    raise SystemExit(run(args.out.resolve(), args.mode))
