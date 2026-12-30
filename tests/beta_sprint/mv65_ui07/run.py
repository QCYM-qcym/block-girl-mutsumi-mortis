"""Check live contextual hints on a private desktop. Staging follows mv64_qa08."""
import json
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
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv65-ui07-"):
        raise ValueError("Use a new E:/godot/qa/mv65-ui07-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/mv33_rt01/keys.gd",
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


def run(out, donor):
    project, sources, cache = prepare(out, donor)
    os.environ["MV33_RT01"] = out.as_posix()
    cmd = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus", "--fixed-fps", "60",
           "--disable-vsync", "--single-window", "--audio-driver", "Dummy", "--log-file", str(out / "run.log"),
           "--script", "res://" + SUITE + "/probe.gd", "--", "--shell-save=user://mv65_ui07/hints.json"]
    meta = dict(head=git("rev-parse", "HEAD"), changes=git("status", "--porcelain", "-uall"),
                engine_sha256=sha(ENGINE), args=cmd, os_input=False, human_qa="NOT_RUN", desktop="private")
    code = isolated(cmd, project, 240)
    log = (out / "run.log").read_text("utf-8", errors="replace")
    report = read(out / "report.json") if (out / "report.json").exists() else {}
    issues = list(report.get("failures", ["missing report"]))
    issues.extend(line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line)
    if code or report.get("levels") != 10 or "Forward+" not in log or "4.7.2.stable" not in log:
        issues.append("exit, renderer or incomplete campaign probe")
    if report:
        slot = Path(report["save"]).resolve()
        if not slot.is_relative_to(out / "profile") or sha(slot) != report["save_sha256"]:
            issues.append("private save")
        if not report["frames"] or any(sha(out / f["file"]) != f["sha256"] for f in report["frames"]):
            issues.append("screenshots")
    if any(sha(project / p) != h for p, h in (sources | cache).items()) or any(
            sha(ROOT / p) != h for p, h in sources.items()):
        issues.append("source or cache drift")
    write(out / "process.json", dict(meta, exit=code, issues=issues, status="FAIL" if issues else "PASS"))
    print(code, report.get("checks"), len(report.get("frames", [])), issues[:8])
    return int(bool(issues))


if __name__ == "__main__":
    raise SystemExit(run(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()))
