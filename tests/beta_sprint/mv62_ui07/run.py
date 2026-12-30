"""MV62 settings checks, using the MV41 isolated stages and MV45 interaction probes."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import sys

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE.parent / x) for x in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated

SAVE = "user://beta_sprint/mv41_ui07/focus.json"
SUITE = HERE.relative_to(ROOT).as_posix()


def prepare(out, donor):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv62-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv62-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/beta_sprint/mv37_ui07/controls.gd", "tests/beta_sprint/ui_motion_native/test_settings.gd",
                "tests/beta_sprint/mv41_ui07/focus.gd", "tests/beta_sprint/mv42_ui07/lower.gd",
                "tests/beta_sprint/mv43_ui07/checks.gd", "tests/beta_sprint/mv45_ui07/layout.gd",
                "tests/foundation/level/baker_fixture.gd", SUITE).splitlines()
    sources = {path: sha(ROOT / path) for path in paths}
    for path in paths:
        dest = project / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / path, dest)
    # A copied cache is usable only with the same assets and import metadata.
    cache = {".godot/uid_cache.bin"}
    for path in paths:
        if not path.endswith(".import"):
            continue
        for name in (path, path.removesuffix(".import")):
            if sources[name] != sha(donor / name):
                raise ValueError("Different import input " + name)
        cache.update(re.findall(r'"res://(\.godot/imported/[^"/]+)"', (project / path).read_text("utf-8")))
    for name in sorted(cache):
        (project / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(donor / name, project / name)
    cache_hashes = {name: sha(project / name) for name in sorted(cache)}
    write(out / "sources.json", sources)
    write(out / "cache.json", cache_hashes)
    return project, sources, cache_hashes


def run(out, donor, audit_only):
    project, sources, cache = prepare(out, donor)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = out / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain"),
                engine_sha256=sha(ENGINE), cache_source=donor.as_posix(), desktop="private, never switched",
                human_qa="NOT_RUN", os_input=False, stderr="NOT_CAPTURED")
    failed = False
    previous = None
    for stage in (["edges"] if audit_only else ["edges", "native", "focus", "cold", "lower"]):
        folder = out / stage
        folder.mkdir()
        os.environ.update(MV37_OUT=folder.as_posix(), MV37_STAGE=stage, MV62_PRIVATE="1")
        os.environ.pop("MV43_HOST", None)
        cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy", "--log-file", str(folder / "run.log")]
        if stage == "native":
            cmd += ["--headless", "--script", "res://tests/beta_sprint/ui_motion_native/test_settings.gd"]
        else:
            script = {"edges":"settings","focus":"audio","cold":"audio","lower":"switches"}[stage]
            slot = {"lower":"user://beta_sprint/mv42_ui07/lower.json",
                    "edges":"user://beta_sprint/mv62_ui07/edges.json"}.get(stage,SAVE)
            cmd += ["--rendering-method", "forward_plus", "--single-window", "--fixed-fps", "60",
                    "--script", "res://" + SUITE + "/" + script + ".gd", "--", "--shell-save=" + slot]
        code = isolated(cmd, project, 180)
        log = (folder / "run.log").read_text(encoding="utf-8", errors="replace")
        issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
        if stage == "native":
            rows = [json.loads(line) for line in log.splitlines() if line.startswith("{") and "NATIVE_SETTINGS_HEADLESS" in line]
            report = rows[0] if len(rows) == 1 else {}
            write(folder / "report.json", report)
        else:
            data = folder / "report.json"
            report = json.loads(data.read_text(encoding="utf-8")) if data.exists() else {}
            if "Forward+" not in log or "4.7.2.stable" not in log or not report.get("finished"):
                issues.append("renderer or incomplete graphical run")
            if report:
                save = Path(report["save"]).resolve()
                if not save.is_relative_to(out / "profile") or (sha(save) if save.exists() else "") != report["end_sha"]:
                    issues.append("isolated settings save")
                if stage == "cold" and (not previous or previous["end_sha"] != report["boot_sha"] or report["boot_sha"] != report["end_sha"]
                                 or previous["pid"] == report["pid"]
                                 or previous["progress"] != report["loaded"]):
                    issues.append("cold restore mismatch")
                if not report["shots"] or any(sha(folder / s["name"]) != s["sha256"] for s in report["shots"]):
                    issues.append("capture integrity")
                if stage == "focus":
                    previous = report
        if code or not report.get("checks") or report.get("failures") != []:
            issues.append("exit code or failed assertions")
        if any(sha(project / p) != h for p, h in (sources | cache).items()) or any(
                sha(ROOT / p) != h for p, h in sources.items()):
            issues.append("source drift")
        write(folder / "process.json", dict(meta, args=cmd, exit=code, issues=issues,
                                            status="FAIL" if issues else "PASS"))
        print(stage, code, report.get("checks"), len(report.get("shots", [])), issues[:5], flush=True)
        failed |= bool(issues)
        if not report or "isolated settings save" in issues:
            break
    return int(failed)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--cache-from", type=Path, default=ROOT)
    parser.add_argument("--edges-only", action="store_true")
    args = parser.parse_args()
    raise SystemExit(run(args.out.resolve(), args.cache_from.resolve(), args.edges_only))
