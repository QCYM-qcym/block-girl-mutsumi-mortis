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
BASE = "66ea92a06629d73e5fa1f3160a8de25e53ef6562"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def prepare(out, donor, use_base):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv72-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv72-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/mv37_ui07/controls.gd",
                "tests/beta_sprint/mv60_ui07/rows.gd", "tests/beta_sprint/mv30_space009/run_isolated.py",
                "tests/beta_sprint/mv30_quality03/runner.py", "tests/beta_sprint/mv30_quality03/receipt.py",
                "tests/beta_sprint/mv68_inter001/probe.gd", "tests/beta_sprint/spatial_formal/shell_lifecycle.gd",
                "tests/beta_sprint/shell_batch_02/delivered_routes.json", SUITE).splitlines()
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
    original = baseline / folder.name
    old = read(original / "report.json")
    info = read(original / "process.json")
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
    if any(old.get(k) != report.get(k) for k in ("layout", "actions", "goals", "notes")):
        issues.append("layout, focus, labels or actions changed")
    before = captures(old)
    if folder.name == "rows":
        for i in (0, 1):
            rest, held = (f"{state}_reduced_{i}" for state in ("rest", "held"))
            if (report["layout"][rest] != report["layout"][held] or
                    captures(report)[rest + ".png"] == captures(report)[held + ".png"]):
                issues.append("need visible press feedback without movement " + held)
    diff = {}
    for name in captures(report):
        base_file = original / name
        if before[name] != sha(base_file):
            issues.append("baseline capture changed " + name)
        regions = bounds_for(report, name)
        if regions != bounds_for(old, name):
            issues.append("row bounds differ " + name)
        with Image.open(base_file) as a, Image.open(folder / name) as b:
            if a.size != b.size:
                issues.append("viewport changed " + name)
                continue
            delta = ImageChops.difference(a.convert("RGB"), b.convert("RGB"))
        diff[name] = {}
        for key, box in regions.items():
            bounds = delta.crop(box).getbbox()
            # A clipped row may expose only its empty top margin.
            height = report["layout"][name[:-4]][key][-1] if folder.name == "rows" else 80
            if not bounds and box[3] - box[1] >= height:
                issues.append("expected row change missing " + name + " " + key)
            diff[name][key] = bounds
            delta.paste((0, 0, 0), tuple(box))
        outside = delta.getbbox()
        if outside:
            # Two identical Forward+ baselines differ by 1/255 on the far
            # translucent arch after L01. All UI remains pixel-exact.
            peak = max(high for low, high in delta.getextrema())
            if (name == "complete.png" and outside[0] >= 535 and outside[1] >= 125
                    and outside[2] <= 730 and outside[3] <= 330 and peak == 1):
                write(folder / "arch_noise.json", {"bounds": outside, "max_channel_delta": peak})
            else:
                issues.append("changes outside active rows " + name + " " + str(outside))
    if before.keys() != diff.keys():
        issues.append("incomplete comparison")
    write(folder / "changed.json", diff)
    return issues


def captures(report):
    if "frames" in report:
        return {name + ".png": digest for name, digest in report["frames"].items()}
    return {shot["name"]: shot["sha256"] for shot in report["shots"]}


def bounds_for(report, name):
    if "notes" in report:
        return report["notes"][name[:-4]]["visible_rows"]
    return report["active"].get(name, {})


def run(stage, out, donor, baseline, use_base, project, sources, cache, actual_row):
    folder = out / stage
    folder.mkdir()
    os.environ.update(MV72_OUT=folder.as_posix(), MV37_OUT=folder.as_posix(), MV37_STAGE="900")
    cmd = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus", "--fixed-fps", "60",
           "--disable-vsync", "--single-window", "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
           "--script", f"res://{SUITE}/{stage}.gd", "--", f"--shell-save=user://mv72_ui07/{stage}.json"]
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain"), args=cmd,
                engine_sha256=sha(ENGINE), cache_source=donor.as_posix(), desktop="private, never switched",
                baseline=baseline.as_posix() if baseline else None, base_row=BASE if use_base else None,
                human_qa="NOT_RUN", os_input=False, stderr="NOT_CAPTURED")
    code = isolated(cmd, project, 240)
    log = (folder / "run.log").read_text(encoding="utf-8", errors="replace")
    report = read(folder / "report.json") if (folder / "report.json").exists() else {}
    issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
    if code or not report.get("checks") or report.get("failures") != []:
        issues.append("exit code or incomplete/failed assertions")
    if "Forward+" not in log or "4.7.2.stable" not in log:
        issues.append("renderer or engine mismatch")
    if any(sha(project / p) != h for p, h in (sources | cache).items()) or any(
            sha(ROOT / p) != h for p, h in (sources | {ROW: actual_row}).items()):
        issues.append("source drift")
    if report:
        if stage == "rows" and not report.get("finished"):
            issues.append("row checks incomplete")
        if stage == "campaign":
            if (len(report["frames"]) != 6 or len(report["goals"]) != 11 or
                    not all(item["real_goal"] for item in report["goals"])):
                issues.append("incomplete progression")
        save = Path(report["save"]).resolve()
        if not save.is_relative_to(out / "profile") or not save.exists() or sha(save) != report["end_sha"]:
            issues.append("profile integrity")
        if not captures(report) or any(sha(folder / name) != h for name, h in captures(report).items()):
            issues.append("capture integrity")
        if baseline and not issues:
            issues += compare(folder, report, baseline)
    write(folder / "process.json", dict(meta, exit=code, issues=issues, status="FAIL" if issues else "PASS"))
    print(stage, code, report.get("checks"), len(captures(report)) if report else 0, issues[:12], flush=True)
    return int(bool(issues))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--cache-from", type=Path, default=ROOT)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--compare", type=Path)
    modes.add_argument("--base-row", action="store_true")
    args = parser.parse_args()
    out, donor = args.out.resolve(), args.cache_from.resolve()
    actual = sha(ROOT / ROW)
    snapshot = prepare(out, donor, args.base_row)
    raise SystemExit(max(run(stage, out, donor, args.compare, args.base_row, *snapshot, actual)
                         for stage in ("rows", "campaign")))
