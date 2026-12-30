"""Verify pause controls on a private desktop. Staging follows mv66_ui07.

Run with OUT CACHE --base, then NEW_OUT CACHE --compare OUT (requires Pillow).
"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE.parent / name) for name in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated

SUITE = HERE.relative_to(ROOT).as_posix()
BASE = "89d0b70d97cd21121610ab74cb2f4fea4ff1b22b"
VIEW = "game/shell/visual_02/menu_view.gd"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def prepare(out, donor, baseline):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv69-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv69-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/mv37_ui07/controls.gd",
                "tests/beta_sprint/mv66_ui07/probe.gd", "tests/beta_sprint/mv30_space009/run_isolated.py",
                "tests/beta_sprint/mv30_quality03/runner.py",
                "tests/beta_sprint/mv30_quality03/receipt.py", SUITE).splitlines()
    sources = {path: sha(ROOT / path) for path in paths}
    if baseline and git("diff", "--name-only", BASE, "--", "game", "production", "prototype",
                        "foundation", "experiments", "project.godot") not in ("", VIEW):
        raise ValueError("Expected only the pause view to differ from the base")
    cache = {".godot/uid_cache.bin"}
    for path in paths:
        dest = project / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        if baseline and path == VIEW:
            dest.write_bytes(subprocess.check_output(["git", "show", BASE + ":" + VIEW], cwd=ROOT))
            sources[path] = sha(dest)
        else:
            shutil.copyfile(ROOT / path, dest)
        if path.endswith(".import"):
            for name in (path, path.removesuffix(".import")):
                if sources[name] != sha(donor / name):
                    raise ValueError("Cache mismatch " + name)
            cache.update(re.findall(r'"res://(\.godot/imported/[^"/]+)"', dest.read_text("utf-8")))
    for name in sorted(cache):
        (project / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(donor / name, project / name)
    hashes = {name: sha(project / name) for name in sorted(cache)}
    write(out / "sources.json", sources)
    write(out / "cache.json", hashes)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = out / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    return project, sources, hashes


def compare(out, previous, stage, report):
    from PIL import Image, ImageChops
    before = previous / stage
    meta = read(before / "process.json")
    old = read(before / "report.json")
    issues = []
    if meta.get("baseline") != BASE or meta["status"] != "PASS" or read(previous / "cache.json") != read(out / "cache.json"):
        return ["invalid baseline"]
    def shared(folder):
        return {p: h for p, h in read(folder / "sources.json").items() if p != VIEW}
    if shared(out) != shared(previous):
        return ["source mismatch"]
    for key in ("pages", "actions", "goals", "disk"):
        if old[key] != report[key]:
            issues.append(key + " changed")
    hashes = {s["name"]: s["sha256"] for s in old["shots"]}
    bounds = {}
    for frame in report["shots"]:
        name = frame["name"]
        if hashes.pop(name, None) != sha(before / name):
            issues.append(name + " baseline hash")
        trace = report["trace"][frame["trace"]]
        pause = trace["screen"] == "pause" and not trace["overlay"]
        with Image.open(before / name) as a, Image.open(out / stage / name) as b:
            box = ImageChops.difference(a.convert("RGB"), b.convert("RGB")).getbbox()
            if a.size != b.size or bool(box) != pause:
                issues.append(name + " unexpected change or missing update")
            if box and pause:
                width = max(330, min(440, b.width * .3))
                bottom = next(p["bottom"] for p in report["pages"] if p["name"] == "pause_" + str(b.width))
                if box[0] < 10 or box[1] < 14 or box[2] > width - 10 or box[3] > bottom:
                    issues.append(name + " outside pause panel")
            bounds[name] = box
    if hashes:
        issues.append("missing frames")
    write(out / stage / "bounds.json", bounds)
    return issues


def run(out, donor, baseline, previous):
    project, sources, cache = prepare(out, donor, baseline)
    os.environ["MV69_SOURCE"] = "base" if baseline else "worktree"
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain", "-uall"),
                baseline=BASE if baseline else None, comparison=str(previous) if previous else None,
                engine_sha256=sha(ENGINE), os_input=False, human_qa="NOT_RUN", desktop="private")
    failed = False
    for stage in ("first", "final"):
        folder = out / stage
        folder.mkdir()
        os.environ.update(MV37_OUT=folder.as_posix(), MV37_STAGE=stage)
        cmd = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus", "--fixed-fps", "60",
               "--disable-vsync", "--single-window", "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
               "--script", "res://" + SUITE + "/probe.gd", "--", f"--shell-save=user://mv69_ui07/{stage}.json"]
        code = isolated(cmd, project, 160)
        log = (folder / "run.log").read_text("utf-8", errors="replace")
        report = read(folder / "report.json") if (folder / "report.json").exists() else {}
        issues = list(report.get("failures", ["missing report"]))
        issues.extend(line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line)
        if code or "Forward+" not in log or "4.7.2.stable" not in log:
            issues.append("exit, renderer")
        if report:
            slot = Path(report["save"]).resolve()
            if not slot.is_relative_to(out / "profile") or sha(slot) != report["save_sha256"]:
                issues.append("private save")
            if not report["shots"] or any(sha(folder / f["name"]) != f["sha256"] for f in report["shots"]):
                issues.append("screenshots")
            if previous and not issues:
                issues += compare(out, previous, stage, report)
        if any(sha(project / p) != h for p, h in (sources | cache).items()) or any(
                sha(ROOT / p) != h for p, h in sources.items() if not (baseline and p == VIEW)):
            issues.append("source or cache drift")
        write(folder / "process.json", dict(meta, args=cmd, exit=code,
                                            issues=issues, status="FAIL" if issues else "PASS"))
        print(stage, code, report.get("checks"), len(report.get("shots", [])), issues[:6], flush=True)
        failed |= bool(issues)
        if not report:
            break
    return int(failed)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("donor", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--base", action="store_true")
    mode.add_argument("--compare", type=Path)
    args = parser.parse_args()
    raise SystemExit(run(args.out.resolve(), args.donor.resolve(), args.base, args.compare))
