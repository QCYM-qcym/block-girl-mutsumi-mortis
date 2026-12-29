"""Mount a verified export in the official editor, with only test code outside the PCK."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "mv31_quality03"))
import campaign as mv
from receipt import failures, chain_failures, INDICES

PIN = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
ROOT = HERE.parents[2]
sha, write = mv.sha, mv.write
TESTS = [
    "tests/playtest/test_batch_01_runtime.gd",
    "tests/beta_sprint/spatial_formal/shell_lifecycle.gd",
    "tests/beta_sprint/mv30_quality03/progression.gd",
    "tests/beta_sprint/mv31_quality03/graphical.gd",
    "tests/beta_sprint/shell_batch_02/delivered_routes.json",
]


def prepare(folder, source, expected):
    if sha(mv.ENGINE) != PIN or sha(source) != expected:
        raise ValueError("engine or PCK digest mismatch")
    folder.mkdir()
    pack = folder / "game.pck"
    shutil.copyfile(source, pack)
    if sha(pack) != expected:
        raise ValueError("copy mismatch")
    # Remap only the external test inheritance chain and route fixture.
    for rel in TESTS:
        content = (ROOT / rel).read_text(encoding="utf8")
        for other in TESTS:
            content = content.replace("res://" + other, (folder / Path(other).name).as_posix())
        content = content.replace("mv31-quality03-", "mv32-quality03-")
        (folder / Path(rel).name).write_bytes(content.encode("utf8"))
    return pack


def run(source, expected, out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv32-quality03-"):
        raise ValueError("use new E:/godot/qa/mv32-quality03-*")
    out.mkdir(exist_ok=False)
    folder, profile = out / "mount", out / "profile"
    pack = prepare(folder, source, expected)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = profile / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)
    inputs = mv.hashes(folder)
    tools = [Path(__file__), Path(mv.__file__), Path(mv.previous.__file__),
             HERE.parent / "mv30_quality03/receipt.py", HERE.parent / "mv30_space009/run_isolated.py"]
    identity = dict(engine_sha256=PIN, sources=inputs, source_pck=str(source), pck_sha256=expected,
                    launcher_sources={p.name: sha(p) for p in tools}, head=mv.previous.git("rev-parse", "HEAD"),
                    test_inputs={rel: sha(ROOT / rel) for rel in TESTS}, mode="EDITOR_MAIN_PACK")
    write(out / "identity.json", identity)
    prior = None
    for stage in INDICES:
        dest = out / stage
        dest.mkdir()
        before = mv.hashes(profile, True)
        if before != (prior["save_files_after"] if prior else {}) or mv.hashes(folder) != inputs:
            raise RuntimeError("save or mount drift")
        os.environ.update(MV31_STAGE=stage, MV31_DIR=str(dest))
        log_path = dest / "run.log"
        cmd = [str(mv.ENGINE), "--main-pack", str(pack), "--resolution", "1280x900",
               "--rendering-method", "forward_plus", "--audio-driver", "Dummy",
               "--log-file", str(log_path), "--script", str(folder / "graphical.gd")]
        try:
            code = mv.isolated(cmd, folder, 330)
        except TimeoutError:
            code = 124
        log = log_path.read_text(encoding="utf8", errors="replace") if log_path.exists() else ""
        errors = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
        report = mv.read_report(dest / "report.json")
        record = dict(**identity, stage=stage, arguments=cmd, exit_code=code, pid=report.get("pid"),
                      source_drift=[] if mv.hashes(folder) == inputs else ["mount changed"],
                      save_files_before=before, save_files_after=mv.hashes(profile, True),
                      report=report, log_errors=errors, stderr="NOT_CAPTURED")
        # Same replacement as mv31 for the headless-only stderr gate.
        issues = [msg for msg in failures(record, stage) if msg != "process/source evidence gate"]
        if code or errors or record["source_drift"] or "4.7.2.stable.official.ed1daf0bf" not in log or "Forward+" not in log:
            issues.append("process, log or mount")
        if (not record["pid"] or report.get("display") != "Windows" or report.get("method") != "forward_plus"
                or report.get("driver") != "d3d12" or not report.get("gpu") or report.get("doubles") != []):
            issues.append("graphical identity")
        save = Path(report.get("absolute_save_path", "")).resolve()
        if (not save.is_relative_to(profile) or not save.is_file() or sha(save) != report.get("final_save_sha256")
                or save.name != "mv31_quality03.json" or not record["save_files_after"]):
            issues.append("private primary save")
        issues += mv.validate_images(dest, report, stage)
        if prior:
            issues += chain_failures(prior, record)
        record.update(status="FAIL" if issues else "PASS", issues=issues)
        write(dest / "process.json", record)
        print(stage, record["status"], record["pid"], report.get("checks"), issues[:4], errors[:3], flush=True)
        if issues:
            return 1
        prior = record
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--pck", type=Path, required=True)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    raise SystemExit(run(args.pck.resolve(), args.sha256, args.out.resolve()))
