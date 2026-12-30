"""Run MV77 QA08 and its rollback check in a private desktop. Adapted from mv77_qa08/run.py."""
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

SUITE = "tests/beta_sprint/mv77_qa08"
OWNER = HERE.relative_to(ROOT).as_posix()
QA = "tests/beta_sprint/mv75_qa08"
RETRY = "tests/beta_sprint/mv76_ui07/retry.gd"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def prepare(out, donor):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv78-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv78-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/mv37_ui07/controls.gd",
                "tests/beta_sprint/mv30_space009/run_isolated.py", "tests/beta_sprint/mv30_quality03/runner.py",
                "tests/beta_sprint/mv30_quality03/receipt.py", RETRY, QA, SUITE, OWNER).splitlines()
    sources = {path: sha(ROOT / path) for path in paths}
    original = sources.copy()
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
    # Adapt only the output prefix in the private copy. All QA08 assertions remain intact.
    for suite, prefix in ((QA, b"qa/mv75-qa08-"), (SUITE, b"qa/mv77-qa08-")):
        rel = suite + "/probe.gd"
        probe = project / rel
        data = probe.read_bytes()
        if data.count(prefix) != 1:
            raise ValueError("QA08 output guard changed")
        probe.write_bytes(data.replace(prefix, b"qa/mv78-ui07-"))
        sources[rel] = sha(probe)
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
    return project, sources, hashes, original


def main(out):
    project, sources, cache, original = prepare(out, Path("E:/godot/worktrees/mv31-integration"))
    handoff = {}
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain", "-uall"), engine_sha256=sha(ENGINE),
                human_qa="NOT_RUN", desktop="private", os_input=False)
    failed = False
    stages = ["restored", "960", "960_cold", "900", "900_cold"]
    for stage in stages:
        width = stage.split("_")[0]
        folder = out / stage
        folder.mkdir()
        os.environ.update(MV37_OUT=folder.as_posix(), MV37_STAGE=stage)
        probe = OWNER + "/restored.gd" if stage == "restored" else SUITE + "/probe.gd"
        slot = "user://mv78_ui07/saved.json" if stage == "restored" else "user://mv75_qa08/" + width + ".json"
        cmd = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus", "--fixed-fps", "60",
               "--disable-vsync", "--single-window", "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
               "--script", "res://" + probe, "--", "--shell-save=" + slot]
        code = isolated(cmd, project, 150)
        report = read(folder / "report.json") if (folder / "report.json").exists() else {}
        log = (folder / "run.log").read_text("utf-8", errors="replace")
        issues = report.get("failures", ["missing report"])
        issues.extend(line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line)
        shots = report.get("frames", {})
        if "Forward+" not in log or "4.7.2.stable" not in log or not report.get("checks"):
            issues.append("renderer, engine or report mismatch")
        if stage.endswith("_cold"):
            if width not in handoff or report.get("boot") != handoff[width]["end"] or report.get("pid") == handoff[width]["pid"]:
                issues.append("cold handoff")
        if report:
            handoff[width] = report
        if len(shots) != (10 if stage == "restored" else 12 if stage.endswith("_cold") else 21):
            issues.append("unexpected image count")
        for name, digest in shots.items():
            if sha(folder / (name + ".png")) != digest:
                issues.append(name)
        write(folder / "process.json", dict(meta, args=cmd, code=code, issues=issues))
        print(stage, code, report.get("checks"), len(shots), issues[:8], flush=True)
        failed |= bool(code or issues)
        if not report:
            break
    for path, digest in (sources | cache).items():
        if sha(project / path) != digest:
            raise ValueError(path)
    if any(sha(ROOT / p) != h for p, h in original.items()):
        raise RuntimeError("Sources changed during the run")
    if not failed:
        for check in ("audit", "rollback"):
            result = subprocess.run([sys.executable, "-B", str(ROOT / SUITE / (check + ".py")), str(out)],
                                    stdout=subprocess.PIPE, text=True)
            print(result.stdout)
            write(out / (check + ".json"), dict(code=result.returncode, log=result.stdout))
            failed |= bool(result.returncode)
    return int(failed)


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]).resolve()))
