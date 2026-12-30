"""Compare the same isolated viewport probe on a source copy and an exported pack."""
from pathlib import Path
import os
import re
import sys
import shutil

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "mv32_quality03"))
import packed
from packed import mv

BASE = "60f0f8b3c287740fb0cc20a4075fa4ad318e2b4d"
SCRIPT = "tests/beta_sprint/mv49_quality03/probe.gd"


def stage(out, source, digest, mode):
    dest = out / mode
    dest.mkdir()
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = dest / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    os.environ["MV49_OUT"] = dest.as_posix()
    project = dest / "project"
    if mode == "pack":
        packed.TESTS = [SCRIPT]
        pack = packed.prepare(project, source, digest)
        args = ["--main-pack", str(pack)]
        script = str(project / "probe.gd")
    else:
        project.mkdir()
        for rel in ["game", "experiments", "foundation", "production", "prototype"]:
            shutil.copytree(packed.ROOT / rel, project / rel)
        for rel in ["project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import", SCRIPT]:
            if (packed.ROOT / rel).exists():
                (project / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(packed.ROOT / rel, project / rel)
        args = ["--path", str(project)]
        script = "res://" + SCRIPT
        if mv.isolated([str(mv.ENGINE), *args, "--headless", "--editor", "--import",
                        "--log-file", str(dest / "import.log")], project, 180):
            raise RuntimeError("source import")
    inputs = mv.hashes(project)
    log = dest / "run.log"
    cmd = [str(mv.ENGINE), *args, "--rendering-method", "forward_plus", "--audio-driver", "Dummy",
           "--fixed-fps", "60", "--disable-vsync", "--log-file", str(log), "--quit-after", "2400", "--script", script]
    code = mv.isolated(cmd, project, 120)
    report = mv.read_report(dest / "report.json")
    logs = log.read_text(encoding="utf8", errors="replace") if log.exists() else ""
    errors = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", logs, re.M)
    rows = report.get("rows", [])
    frames = report.get("frames", {})
    save = Path(report.get("save", "")).resolve()
    ok = (code == 0 and not errors and "4.7.2.stable.official.ed1daf0bf" in logs and "Forward+" in logs
          and report.get("checks", 0) > 0 and report.get("failures") == [] and report.get("pid")
          and report.get("method") == "forward_plus" and report.get("driver") == "d3d12"
          and report.get("display") == "Windows" and inputs == mv.hashes(project) and len(rows) == 6
          and save.is_relative_to(dest / "profile") and mv.sha(save) == report["digest"]
          and len(frames) == 10 and all(mv.sha(dest / (k+".png")) == h for k,h in frames.items()))
    mv.write(dest / "process.json", dict(passed=bool(ok), args=cmd, sources=inputs, exit_code=code,
             pid=report.get("pid"), checks=report.get("checks"), errors=errors, stderr="NOT_CAPTURED"))
    print(mode, bool(ok), report.get("checks"), errors[:6], flush=True)
    return bool(ok), rows


def main(export, out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv49-quality03-"):
        raise ValueError("new QA folder required")
    if mv.read_report(export / "origin.json")["commit"] != BASE:
        raise ValueError("expected matching export")
    digest = mv.read_report(export / "files.json")["Mutsumi.pck"]
    out.mkdir()
    results = [stage(out, export / "trial/Mutsumi.pck", digest, mode) for mode in ("pack", "source")]
    same = bool(results[0][1]) and results[0][1] == results[1][1]
    passed = all(ok for ok, _ in results) and same
    mv.write(out / "comparison.json", dict(base=BASE, head=mv.previous.git("rev-parse", "HEAD"),
             export=str(export), engine=packed.PIN, pck=digest, probe=mv.sha(HERE / "probe.gd"),
             launcher=mv.sha(Path(__file__)), same_rows=same, passed=passed))
    return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main(*(Path(arg).resolve() for arg in sys.argv[1:])))
