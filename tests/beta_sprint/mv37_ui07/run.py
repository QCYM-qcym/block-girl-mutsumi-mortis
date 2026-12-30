"""Focused input probes. Read-only sources, fresh project and profile per run."""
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

SAVE = "user://beta_sprint/mv37_ui07/controls.json"
SUITE = HERE.relative_to(ROOT).as_posix()


def prepare(out, donor):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv37-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv37-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd",
                "tests/beta_sprint/mv30_space009/run_isolated.py", "tests/beta_sprint/mv30_quality03/runner.py",
                "tests/beta_sprint/mv30_quality03/receipt.py", SUITE).splitlines()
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


def run(out, donor, stages):
    project, sources, cache = prepare(out, donor)
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain"),
                engine_sha256=sha(ENGINE), cache_source=donor.as_posix(), desktop="private, never switched",
                human_qa="NOT_RUN", os_input=False, stderr="NOT_CAPTURED")
    previous = None
    failed = False
    for stage in stages:
        folder = out / stage
        folder.mkdir()
        shared = stage in ("menu", "replay", "new_960_earned")
        profile = (out if shared else folder) / "profile"
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
            path = profile / key
            path.mkdir(parents=True, exist_ok=True)
            os.environ[key] = str(path)
        os.environ["MV37_OUT"] = folder.as_posix()
        os.environ["MV37_STAGE"] = stage
        command = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus",
                   "--single-window", "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
                   "--script", "res://" + SUITE + "/controls.gd", "--", "--shell-save=" + SAVE]
        code = isolated(command, project, 180)
        log = (folder / "run.log").read_text(encoding="utf-8", errors="replace")
        data = folder / "report.json"
        report = json.loads(data.read_text(encoding="utf-8")) if data.exists() else {}
        issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
        if code or not report.get("checks") or not report.get("finished") or report.get("stage") != stage:
            issues.append("abnormal exit or incomplete run")
        if report.get("failures") != [] and not any("FAIL:" in s for s in issues):
            issues.append("failed assertions")
        if "Forward+" not in log or "4.7.2.stable" not in log:
            issues.append("renderer or engine mismatch")
        if any(sha(project / p) != h for p, h in (sources | cache).items()) or any(
                sha(ROOT / p) != h for p, h in sources.items()):
            issues.append("source drift")
        if report:
            save = Path(report["save"]).resolve()
            if not save.is_relative_to(profile) or (sha(save) if save.exists() else "") != report["end_sha"]:
                issues.append("profile integrity")
            elif save.exists():
                wire = json.loads(save.read_text(encoding="utf-8"))
                if json.loads(wire["payload"]) != report["progress"]:
                    issues.append("saved progress differs")
                shutil.copyfile(save, folder / "progress.json")
            if previous and shared and (report["boot_sha"] != previous["end_sha"]
                                        or report["pid"] == previous["pid"]
                                        or report["loaded"] != previous["progress"]):
                issues.append("cold handoff")
            if not report["shots"] or any(sha(folder / s["name"]) != s["sha256"] for s in report["shots"]):
                issues.append("capture integrity")
        previous = report
        write(folder / "process.json", dict(meta, args=command, exit=code, issues=issues,
                                            status="FAIL" if issues else "PASS"))
        print(stage, code, report.get("checks"), len(report.get("shots", [])), issues[:10], flush=True)
        failed |= bool(issues)
        if not report.get("finished") or "profile integrity" in issues:
            break
    return int(failed)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--cache-from", type=Path, default=ROOT, help="matching Godot 4.7.2 project")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--menu-only", action="store_true")
    matrix = [f"{kind}_{w}" for w in (900, 960, 1280, 1920) for kind in ("apply", "cancel", "new")]
    matrix.append("new_1920_lower")
    modes.add_argument("--probe", choices=matrix)
    modes.add_argument("--earned", action="store_true")
    modes.add_argument("--matrix", action="store_true")
    args = parser.parse_args()
    stages = ["menu", "replay"]
    if args.menu_only:
        stages = ["menu"]
    if args.probe:
        stages = [args.probe]
    if args.earned:
        stages += ["new_960_earned"]
    if args.matrix:
        stages = matrix
    raise SystemExit(run(args.out.resolve(), args.cache_from.resolve(), stages))
