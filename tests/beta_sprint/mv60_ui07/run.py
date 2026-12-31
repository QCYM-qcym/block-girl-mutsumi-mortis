"""Capture native menu rows on a private desktop, then compare with the base run."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

from PIL import Image, ImageChops

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE.parent / name) for name in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated

ROW = "game/shell/visual_02/menu_row.gd"
SUITE = HERE.relative_to(ROOT).as_posix()
BASE = "b90cff71155519c512a0c83b149800dec9a4df35"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def prepare(out, donor, use_base):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv60-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv60-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/mv37_ui07/controls.gd",
                SUITE).splitlines()
    sources = {path: sha(ROOT / path) for path in paths}
    cache = {".godot/uid_cache.bin"}
    for path in paths:
        dest = project / path
        dest.parent.mkdir(parents=True, exist_ok=True)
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
    if use_base:
        # Same test driver and assets, substituting only the exact baseline row
        # inside this private copy. The worktree is always read-only.
        (project / ROW).write_bytes(subprocess.check_output(["git", "show", BASE + ":" + ROW], cwd=ROOT))
        sources[ROW] = sha(project / ROW)
    write(out / "sources.json", sources)
    write(out / "cache.json", hashes)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = out / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    return project, sources, hashes


def compare(folder, report, baseline):
    old = read(baseline / "rows/report.json")
    info = read(baseline / "rows/process.json")
    if (baseline / "project" / ROW).read_bytes() != subprocess.check_output(["git", "show", BASE + ":" + ROW], cwd=ROOT):
        return ["baseline row hash differs"]
    if (info.get("base_row") != BASE or info["status"] != "PASS" or old["failures"]
            or read(baseline / "cache.json") != read(folder.parent / "cache.json")):
        return ["invalid baseline"]
    def shared(root):
        return {p: h for p, h in read(root / "sources.json").items() if p != ROW and not p.endswith(".md")}
    if shared(folder.parent) != shared(baseline):
        return ["shared sources differ"]
    issues = []
    if old["layout"] != report["layout"] or old["actions"] != report["actions"]:
        issues.append("layout, focus, labels or actions changed")
    before = {shot["name"]: shot["sha256"] for shot in old["shots"]}
    diff = {}
    for shot in report["shots"]:
        name = shot["name"]
        base_file = baseline / "rows" / name
        if before[name] != sha(base_file):
            issues.append("baseline capture changed " + name)
        regions = report["active"].get(name, {})
        if regions != old["active"].get(name, {}):
            issues.append("row bounds differ " + name)
        if not regions and before[name] != shot["sha256"]:
            issues.append("non-target screen changed " + name)
        with Image.open(base_file) as a, Image.open(folder / name) as b:
            delta = ImageChops.difference(a.convert("RGB"), b.convert("RGB"))
        diff[name] = {}
        for key, box in regions.items():
            bounds = delta.crop(box).getbbox()
            # A clipped row may expose only its empty top margin.
            height = report["layout"][name[:-4]][key][-1]
            if not bounds and box[3] - box[1] >= height:
                issues.append("expected row change missing " + name + " " + key)
            diff[name][key] = bounds
            delta.paste((0, 0, 0), tuple(box))
        if delta.getbbox():
            issues.append("changes outside active rows " + name + " " + str(delta.getbbox()))
    if before.keys() != diff.keys():
        issues.append("incomplete comparison")
    write(folder / "changed.json", diff)
    return issues


def run(out, donor, baseline, use_base):
    actual_row = sha(ROOT / ROW)
    project, sources, cache = prepare(out, donor, use_base)
    folder = out / "rows"
    folder.mkdir()
    os.environ["MV60_OUT"] = folder.as_posix()
    cmd = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus", "--fixed-fps", "60",
           "--single-window", "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
           "--script", "res://" + SUITE + "/rows.gd", "--", "--shell-save=user://beta_sprint/mv60_ui07/rows.json"]
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain"), args=cmd,
                engine_sha256=sha(ENGINE), cache_source=donor.as_posix(), desktop="private, never switched",
                baseline=baseline.as_posix() if baseline else None, base_row=BASE if use_base else None,
                human_qa="NOT_RUN", os_input=False, stderr="NOT_CAPTURED")
    code = isolated(cmd, project, 240)
    log = (folder / "run.log").read_text(encoding="utf-8", errors="replace")
    report = read(folder / "report.json") if (folder / "report.json").exists() else {}
    issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
    if code or not report.get("checks") or report.get("failures") != [] or not report.get("finished"):
        issues.append("exit code or incomplete/failed assertions")
    if "Forward+" not in log or "4.7.2.stable" not in log:
        issues.append("renderer or engine mismatch")
    if any(sha(project / p) != h for p, h in (sources | cache).items()) or any(
            sha(ROOT / p) != h for p, h in (sources | {ROW: actual_row}).items()):
        issues.append("source drift")
    if report:
        save = Path(report["save"]).resolve()
        if not save.is_relative_to(out / "profile") or not save.exists() or sha(save) != report["end_sha"]:
            issues.append("profile integrity")
        if not report["shots"] or any(sha(folder / s["name"]) != s["sha256"] for s in report["shots"]):
            issues.append("capture integrity")
        if baseline:
            issues += compare(folder, report, baseline)
    write(folder / "process.json", dict(meta, exit=code, issues=issues, status="FAIL" if issues else "PASS"))
    print(code, report.get("checks"), len(report.get("shots", [])), issues[:12])
    return int(bool(issues))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--cache-from", type=Path, default=ROOT)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--compare", type=Path)
    modes.add_argument("--base-row", action="store_true")
    args = parser.parse_args()
    raise SystemExit(run(args.out.resolve(), args.cache_from.resolve(), args.compare, args.base_row))
