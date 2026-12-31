"""Private desktop UI review. Adapted from mv62_content06 and mv60_qa08, using mv50_qa08 staging."""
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
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv70-content06-"):
        raise ValueError("Use a new E:/godot/qa/mv70-content06-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/mv49_quality03/probe.gd",
                "tests/beta_sprint/mv30_space009/run_isolated.py", "tests/beta_sprint/mv30_quality03/runner.py",
                "tests/beta_sprint/mv30_quality03/receipt.py", "tests/beta_sprint/mv30_content06/test_hints.gd", SUITE).splitlines()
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


def main(out):
    project, sources, cache = prepare(out, Path("E:/godot/worktrees/mv31-integration"))
    log_path = out / "guide.log"
    code = isolated([str(ENGINE), "--headless", "--path", str(project), "--log-file", str(log_path),
                     "--script", "res://tests/beta_sprint/mv30_content06/test_hints.gd", "--", "--evidence-dir=" + out.as_posix()], project, 60)
    log = log_path.read_text("utf-8")
    failed = bool(code or "ERROR:" in log or "WARNING:" in log or read(out / "report.json")["failures"])
    print("guide", code, "FAIL" if failed else "PASS", flush=True)
    if failed:
        return 1
    for stage in ("900", "960"):
        folder = out / stage
        folder.mkdir()
        os.environ.update(MV49_OUT=folder.as_posix())
        cmd = [str(ENGINE), "--path", str(project), "--rendering-method", "forward_plus", "--fixed-fps", "60",
               "--disable-vsync", "--single-window", "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
               "--script", "res://" + SUITE + "/probe.gd", "--", "--shell-save=user://mv70_content06/" + stage + ".json"]
        code = isolated(cmd, project, 150)
        report = read(folder / "report.json") if (folder / "report.json").exists() else {}
        log = (folder / "run.log").read_text("utf-8", errors="replace")
        issues = report.get("failures", ["missing report"])
        issues.extend(line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line)
        shots = report.get("frames", {})
        if len(shots) != 12:
            issues.append("unexpected image count")
        for name, digest in shots.items():
            if sha(folder / (name + ".png")) != digest:
                issues.append(name)
        write(folder / "process.json", dict(head=git("rev-parse", "HEAD"), engine_sha256=sha(ENGINE),
              args=cmd, code=code, issues=issues, human_qa="NOT_RUN", desktop="private", os_input=False))
        print(stage, code, len(shots), issues, flush=True)
        failed |= bool(code or issues)
        if not report:
            break
    for path, digest in (sources | cache).items():
        if sha(project / path) != digest:
            raise ValueError(path)
    return int(failed)


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]).resolve()))
