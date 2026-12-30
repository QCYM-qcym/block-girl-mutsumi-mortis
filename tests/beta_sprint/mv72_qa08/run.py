"""Private desktop UI review. Staging follows mv71_qa08."""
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
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv72-qa08-"):
        raise ValueError("Use a new E:/godot/qa/mv72-qa08-* directory")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Expected official Godot 4.7.2")
    out.mkdir(exist_ok=False)
    project = out / "project"
    paths = git("-c", "core.quotePath=false", "ls-files", "--cached", "--others", "--exclude-standard",
                "--", "game", "production", "prototype", "foundation", "experiments", "project.godot",
                "default_bus_layout.tres", "icon.svg", "icon.svg.import", "tests/playtest/test_batch_01_runtime.gd",
                "tests/foundation/level/baker_fixture.gd", "tests/beta_sprint/spatial_formal/shell_lifecycle.gd",
                "tests/beta_sprint/shell_batch_02/delivered_routes.json",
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


def variant(project):
    # Only called on a fresh copy under the isolated evidence root.
    if project.name != "shared" or project.parent.parent != Path("E:/godot/qa"):
        raise ValueError(project)
    rules = project / "foundation/rules"
    changes = {}
    for name, old, new in [
        ("derived_state_resolver.gd", "var resolved := snapshot(level, state)\n\tif not resolved.ok:\n\t\treturn _light_failure",
         "return light_checked(level,state,face_id,snapshot(level,state))\n\n\n"
         "static func light_checked(level: Dictionary,state: Dictionary,face_id: StringName,resolved: Dictionary) -> Dictionary:\n"
         "\tif not resolved.ok:\n\t\treturn _light_failure"),
        ("puzzle_rule_kernel.gd", "Derived.light(level, candidate, face.face_id)",
         "Derived.light_checked(level, candidate, face.face_id, snapshot)")]:
        path = rules / name
        source = path.read_text("utf8")
        if source.count(old) != 1:
            raise ValueError(name)
        path.write_text(source.replace(old, new), encoding="utf8", newline="\n")
        changes[path.relative_to(project).as_posix()] = sha(path)
    return changes


def main(out):
    project, sources, cache = prepare(out, Path("E:/godot/worktrees/mv31-integration"))
    shared = out / "shared"
    shutil.copytree(project, shared)
    changes = variant(shared)
    write(out / "variant.json", changes)
    refs = {}
    for stage in ("cpu_a", "cpu_b", "cpu_b2", "cpu_a2", "gl_b", "gl_a"):
        root = shared if "_b" in stage else project
        folder = out / stage
        folder.mkdir()
        os.environ.update(MV72_OUT=folder.as_posix())
        cpu = stage.startswith("cpu")
        driver = ["--headless"] if cpu else ["--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3"]
        cmd = [str(ENGINE), "--path", str(root), *driver, "--disable-vsync", "--single-window",
               "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
               "--script", "res://" + SUITE + "/probe.gd", "--", "--shell-save=user://mv72_qa08/" + stage + ".json"]
        code = isolated(cmd, root, 320)
        report = read(folder / "report.json") if (folder / "report.json").exists() else {}
        log = (folder / "run.log").read_text("utf-8", errors="replace")
        issues = report.get("failures", ["missing report"])
        issues.extend(line for line in log.splitlines() if "ERROR:" in line or "WARNING:" in line)
        outputs = report.get("outputs", [])
        if not outputs or len(report.get("rows", [])) != (9 if cpu else 6):
            issues.append("incomplete")
        if refs.setdefault(cpu, outputs) != outputs:
            issues.append("output drift")
        write(folder / "process.json", dict(head=git("rev-parse", "HEAD"), engine_sha256=sha(ENGINE),
              args=cmd, code=code, issues=issues, human_qa="NOT_RUN", desktop="private", os_input=False))
        print(stage, code, len(outputs), issues[:3], flush=True)
        if code or issues:
            return 1
    for path, digest in (sources | cache).items():
        if sha(project / path) != digest or sha(shared / path) != changes.get(path, digest):
            raise ValueError(path)
    for path, digest in sources.items():
        if sha(ROOT / path) != digest:
            raise ValueError(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]).resolve()))
