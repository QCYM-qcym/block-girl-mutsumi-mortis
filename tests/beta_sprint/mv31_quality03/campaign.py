"""Windows private-desktop Forward+ campaign. Run once per fresh evidence root."""
import os
import sys
import json
import re
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / name) for name in ("mv30_quality03", "mv30_space009")]
import runner as previous
from receipt import IDS, INDICES, failures, chain_failures
from run_isolated import isolated
from PIL import Image

BASE = "8bfd7c0f07b2dff840f429229fdc1f9972224662"
ENGINE = previous.ENGINE
sha, write = previous.sha, previous.write


def read_report(path):
    try:
        value = json.loads(path.read_text(encoding="utf-8-sig"))
        return value if isinstance(value, dict) else {}
    except (ValueError, OSError):
        return {}


def validate_images(folder, report, stage):
    expected = [("menu", "")]
    for index in INDICES[stage]:
        expected.extend((kind, IDS[index]) for kind in ("start", "complete"))
    frames = report.get("frames")
    if not isinstance(frames, list) or len(frames) != len(expected):
        return ["missing frames"]
    last = 0
    seen = set()
    for i, (frame, pair) in enumerate(zip(frames, expected)):
        name = f"{i:02d}_{pair[0]}_{pair[1]}.png"
        path = folder / name
        if (not isinstance(frame, dict) or (frame.get("kind"), frame.get("id")) != pair
                or frame.get("file") != name or type(frame.get("draw")) != int or frame["draw"] <= last
                or not path.is_file() or sha(path) != frame.get("sha256") or frame["sha256"] in seen):
            return ["invalid frame " + name]
        last = frame["draw"]
        seen.add(frame["sha256"])
        try:
            with Image.open(path) as im:
                if im.size != (1280, 900) or len(im.convert("RGB").resize((64, 36)).getcolors(2304)) < 16:
                    return ["blank or wrong resolution " + name]
        except OSError:
            return ["unreadable " + name]
    return []


def hashes(root, saves=False):
    return {p.relative_to(root).as_posix(): sha(p) for p in root.rglob("*")
            if p.is_file() and ".godot" not in p.relative_to(root).parts
            and (not saves or p.name.endswith((".json", ".json.bak")))}


def campaign(out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv31-quality03-"):
        raise ValueError("Use a new E:/godot/qa/mv31-quality03-* folder")
    if sha(ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("expected official 4.7.2")
    previous.BASE = BASE
    previous.COPY_ROOTS = previous.COPY_ROOTS + ["tests/beta_sprint/mv31_quality03"]
    previous.prepare(out, None)
    project, profile = out / "project", out / "profile"
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = profile / key
        folder.mkdir(parents=True)
        os.environ[key] = str(folder)
    cmd = [str(ENGINE), "--path", str(project)]
    code = isolated(cmd + ["--headless", "--editor", "--import", "--log-file", str(out / "import.log")], project, 240)
    if code:
        raise RuntimeError("import failed")
    import_log = (out / "import.log").read_text(encoding="utf8", errors="replace")
    if "ERROR:" in import_log:
        raise RuntimeError("import log has errors")
    write(out / "import.json", dict(exit_code=code, head=previous.git("rev-parse", "HEAD"),
          warnings=[line for line in import_log.splitlines() if "WARNING:" in line]))
    sources = hashes(project)
    prior = None
    for stage in INDICES:
        folder = out / stage
        folder.mkdir()
        os.environ.update(MV31_STAGE=stage, MV31_DIR=str(folder))
        args = cmd + ["--resolution", "1280x900", "--rendering-method", "forward_plus",
                      "--audio-driver", "Dummy", "--log-file", str(folder / "run.log"),
                      "--script", "res://tests/beta_sprint/mv31_quality03/graphical.gd"]
        before = hashes(profile, True)
        if before != (prior["save_files_after"] if prior else {}):
            raise RuntimeError("profile changed")
        try:
            code = isolated(args, project, 330)
        except TimeoutError:
            code = 124
        report = read_report(folder / "report.json")
        log_path = folder / "run.log"
        log = log_path.read_text(encoding="utf8", errors="replace") if log_path.exists() else ""
        errors = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:|SCRIPT ERROR:).*$", log, re.M)
        record = dict(stage=stage, arguments=args, exit_code=code, pid=report.get("pid"),
                      sources=sources, source_drift=[] if hashes(project) == sources else ["changed"],
                      launcher_sources={str(p.name): sha(p) for p in [Path(__file__), Path(previous.__file__),
                          HERE.parent / "mv30_quality03/receipt.py", HERE.parent / "mv30_space009/run_isolated.py"]},
                      engine_sha256=sha(ENGINE), report=report, save_files_before=before,
                      save_files_after=hashes(profile, True), log_errors=errors, stderr="NOT_CAPTURED")
        # isolated() returns only an exit code. Replace mv30's combined process
        # gate with explicit source, exit and Godot log checks, never claim stderr.
        issues = [s for s in failures(record, stage) if s != "process/source evidence gate"]
        if code or record["source_drift"] or errors or "Forward+" not in log or "4.7.2.stable" not in log:
            issues.append("process/source/engine log")
        if (report.get("display") != "Windows" or report.get("method") != "forward_plus"
                or report.get("driver") != "d3d12" or not report.get("gpu") or not record["pid"] or report.get("doubles") != []):
            issues.append("missing graphical identity")
        save = Path(report.get("absolute_save_path", "")).resolve()
        if (not save.is_relative_to(profile) or not save.is_file() or sha(save) != report.get("final_save_sha256")
                or save.name != "mv31_quality03.json" or not record["save_files_after"]):
            issues.append("private primary save")
        issues += validate_images(folder, report, stage)
        if prior:
            issues += chain_failures(prior, record)
        record.update(status="FAIL" if issues else "PASS", issues=issues)
        write(folder / "process.json", record)
        print(stage, record["status"], record["pid"], report.get("checks"), issues, errors[:3], flush=True)
        if issues:
            return 1
        prior = record
    return 0


if __name__ == "__main__":
    raise SystemExit(campaign(Path(sys.argv[1]).resolve()))
