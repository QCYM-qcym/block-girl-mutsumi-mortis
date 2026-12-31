"""Check pause, results and retry on a private desktop. Staging follows mv64_qa08."""
import json
import threading
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re
import shutil
import sys


HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE.parent / name) for name in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated

SUITE = HERE.relative_to(ROOT).as_posix()


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def prepare(out, donor):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv66-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv66-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/mv37_ui07/controls.gd",
                "tests/beta_sprint/mv30_space009/run_isolated.py", "tests/beta_sprint/mv30_quality03/runner.py",
                "tests/beta_sprint/mv30_quality03/receipt.py", SUITE).splitlines()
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
    write(out / "sources.json", sources)
    write(out / "cache.json", hashes)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = out / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    return project, sources, hashes


def hold_slot(folder, stop):
    # Same Windows read-handle check as mv62_inter001. Only our own profile.
    request = folder / "lock"
    while not request.exists() or not request.stat().st_size:
        if stop.wait(.01):
            return False
    path = Path(request.read_text(encoding="utf8")).resolve()
    if not path.is_relative_to(folder.parent / "profile/APPDATA") or path.parts[-2:] != ("mv66_ui07", folder.name + ".json"):
        raise ValueError("Expected our disposable slot")
    with path.open("rb"):
        before = sha(path)
        (folder / "locked").touch()
        while not (folder / "release").exists():
            if stop.wait(.01):
                return False
        intact = sha(path) == before
    (folder / "released").touch()
    return intact


def run(out, donor):
    project, sources, cache = prepare(out, donor)
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain", "-uall"),
                engine_sha256=sha(ENGINE), os_input=False, human_qa="NOT_RUN", desktop="private")
    failed = False
    for stage in ("first", "final"):
        folder = out / stage
        folder.mkdir()
        os.environ.update(MV37_OUT=folder.as_posix(), MV37_STAGE=stage)
        cmd = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus", "--fixed-fps", "60",
               "--disable-vsync", "--single-window", "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
               "--script", "res://" + SUITE + "/probe.gd", "--", f"--shell-save=user://mv66_ui07/{stage}.json"]
        stop = threading.Event()
        with ThreadPoolExecutor(max_workers=1) as pool:
            watcher = pool.submit(hold_slot, folder, stop)
            try:
                code = isolated(cmd, project, 160)
            finally:
                stop.set()
            intact = watcher.result()
        log = (folder / "run.log").read_text("utf-8", errors="replace")
        report = read(folder / "report.json") if (folder / "report.json").exists() else {}
        issues = list(report.get("failures", ["missing report"]))
        issues.extend(line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line)
        if code or not intact or "Forward+" not in log or "4.7.2.stable" not in log:
            issues.append("exit, renderer or slot integrity")
        if report:
            slot = Path(report["save"]).resolve()
            if not slot.is_relative_to(out / "profile") or sha(slot) != report["save_sha256"]:
                issues.append("private save")
            if not report["shots"] or any(sha(folder / f["name"]) != f["sha256"] for f in report["shots"]):
                issues.append("screenshots")
        if any(sha(project / p) != h for p, h in (sources | cache).items()) or any(
                sha(ROOT / p) != h for p, h in sources.items()):
            issues.append("source or cache drift")
        write(folder / "process.json", dict(meta, args=cmd, exit=code, intact=intact,
                                            issues=issues, status="FAIL" if issues else "PASS"))
        print(stage, code, report.get("checks"), len(report.get("shots", [])), issues[:6], flush=True)
        failed |= bool(issues)
        if not report:
            break
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(run(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()))
