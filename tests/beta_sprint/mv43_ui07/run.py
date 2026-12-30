"""Lower settings audit using engine-local events on a private Windows desktop. Read-only sources, fresh project and profile per run."""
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
sys.path[:0] = [str(HERE.parent / x) for x in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated

SAVE = "user://beta_sprint/mv42_ui07/lower.json"
SUITE = HERE.relative_to(ROOT).as_posix()
INTEGRATION = "a438a1d100994095c0b818b2bfc3b7562c23bb70"
HOST_FILES = ("game/shell/game_feel_host.gd", "game/levels/mutsumi/spatial_chapter/spatial_level.gd")


def prepare(out, donor):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv43-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv43-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/beta_sprint/mv37_ui07/controls.gd", "tests/beta_sprint/mv42_ui07/lower.gd",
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


def run(out, donor, with_host):
    project, sources, cache = prepare(out, donor)
    tested = sources.copy()
    if with_host:
        # Two files from the exact 00 commit, in the private test copy only.
        for path in HOST_FILES:
            content = subprocess.check_output(["git", "-C", str(ROOT), "show", INTEGRATION + ":" + path])
            (project / path).write_bytes(content)
            tested[path] = sha(project / path)
    write(out / "tested.json", tested)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = out / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    meta = dict(host_overlay=INTEGRATION if with_host else None, head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain"),
                engine_sha256=sha(ENGINE), cache_source=donor.as_posix(), desktop="private, never switched",
                human_qa="NOT_RUN", os_input=False, stderr="NOT_CAPTURED")
    folder = out / "checks"
    folder.mkdir()
    os.environ.update(MV37_OUT=folder.as_posix(), MV37_STAGE="checks", MV43_PRIVATE="1", MV43_HOST=str(int(with_host)))
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
           "--rendering-method", "forward_plus", "--single-window", "--fixed-fps", "60",
           "--script", "res://" + SUITE + "/checks.gd", "--", "--shell-save=" + SAVE]
    code = isolated(cmd, project, 180)
    log = (folder / "run.log").read_text(encoding="utf-8", errors="replace")
    issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
    data = folder / "report.json"
    report = json.loads(data.read_text(encoding="utf-8")) if data.exists() else {}
    if code or "Forward+" not in log or "4.7.2.stable" not in log or not report.get("finished"):
        issues.append("renderer or incomplete graphical run")
    if report:
        slot = Path(report["save"]).resolve()
        if not slot.is_relative_to(out / "profile") or not slot.exists() or sha(slot) != report["end_sha"]:
            issues.append("isolated settings save")
        elif json.loads(json.loads(slot.read_text(encoding="utf-8"))["payload"]) != report["progress"]:
            issues.append("saved payload differs")
        if not report["shots"] or any(sha(folder / s["name"]) != s["sha256"] for s in report["shots"]):
            issues.append("capture integrity")
    if not report.get("checks") or report.get("failures") != []:
        issues.append("failed assertions")
    if any(sha(project / p) != h for p, h in (tested | cache).items()) or any(
            sha(ROOT / p) != h for p, h in sources.items()):
        issues.append("source drift")
    write(folder / "process.json", dict(meta, args=cmd, exit=code, issues=issues,
                                        status="FAIL" if issues else "PASS"))
    print(code, report.get("checks"), len(report.get("shots", [])), issues[:6], flush=True)
    return int(bool(issues))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--cache-from", type=Path, default=ROOT)
    parser.add_argument("--with-host", action="store_true", help="also use 00's pinned hint files in the private copy")
    args = parser.parse_args()
    raise SystemExit(run(args.out.resolve(), args.cache_from.resolve(), args.with_host))
