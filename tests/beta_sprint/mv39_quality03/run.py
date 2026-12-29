"""Private desktop lab smoke test against an Owner12 export, using mv32 mount helpers."""
from pathlib import Path
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "mv32_quality03"))
import packed


def run(export, out):
    mv = packed.mv
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv39-quality03-"):
        raise ValueError("new isolated mv39-quality03-* folder required")
    source = export / "trial/Mutsumi.pck"
    digest = mv.read_report(export / "files.json")["Mutsumi.pck"]
    commit = mv.read_report(export / "origin.json")["commit"]
    out.mkdir()
    mount = out / "mount"
    # Only this external probe. No project, routes, game code or local baker fixture.
    packed.TESTS = ["tests/beta_sprint/mv39_quality03/lab.gd"]
    pack = packed.prepare(mount, source, digest)
    inputs = mv.hashes(mount)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = out / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    os.environ["MV39_OUT"] = out.as_posix()
    log = out / "run.log"
    args = [str(mv.ENGINE), "--main-pack", str(pack), "--resolution", "1280x900",
            "--rendering-method", "forward_plus", "--audio-driver", "Dummy",
            "--log-file", str(log), "--quit-after", "1800", "--script", str(mount / "lab.gd")]
    try:
        code = mv.isolated(args, mount, 100)
    except TimeoutError:
        code = 124
    report = mv.read_report(out / "report.json")
    logs = log.read_text(encoding="utf8", errors="replace") if log.exists() else ""
    errors = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", logs, re.M)
    files = {str(p.resolve()): mv.sha(p) for p in (out / "profile").rglob("beta_progress.json*") if p.is_file()}
    before = {str(Path(p).resolve()): h for p, h in report.get("baseline", {}).items()}
    frames = report.get("frames", {})
    rows = [(r["map"], r["cube"], r["goal"], r["commits"]) for r in report.get("rows", [])]
    ok = (code == 0 and not errors and "4.7.2.stable.official.ed1daf0bf" in logs and "Forward+" in logs
          and report.get("checks", 0) > 0 and report.get("failures") == [] and report.get("pid")
          and report.get("method") == "forward_plus" and report.get("driver") == "d3d12"
          and report.get("display") == "Windows" and len(before) == 2 and before == files
          and inputs == mv.hashes(mount) and inputs["game.pck"] == digest
          and rows == [(m, c, n == 2, n) for m in "ab" for n,c in enumerate(["target","exit"],1)]
          and len(frames) == 10 and all(mv.sha(out / (label + ".png")) == h for label,h in frames.items()))
    mv.write(out / "process.json", dict(passed=bool(ok), export_commit=commit, source=str(source),
             args=args, sources=inputs, engine_sha256=packed.PIN, launcher_sha256=mv.sha(Path(__file__)),
             exit_code=code, errors=errors, checks=report.get("checks"), pid=report.get("pid"),
             saves_after=files, mode="EDITOR_MAIN_PACK", stderr="NOT_CAPTURED", human_qa="NOT_RUN"))
    print(bool(ok), code, report.get("checks"), report.get("failures"), errors[:4])
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(run(*(Path(arg).resolve() for arg in sys.argv[1:])))
