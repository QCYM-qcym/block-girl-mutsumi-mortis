"""Compare the two classic HUD revisions on private desktops, without any OS input."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / name) for name in ("mv30_quality03", "mv30_space009")]
sys.path.insert(0, str(HERE.parent))
from runner import ROOT, ENGINE, git, sha, write
from mv65_rt01.run import PIN, execute

BASE = "0db43bf0089734865a52a9d3d8cf25e537ee2409"
BEFORE = "391c7b4e413d67ce30fe597de5af3b2c6cd7d7fb"
HUD = "game/levels/mutsumi/batch_01/l01_3d/l01_presented.gd"
SCRIPT = HERE.relative_to(ROOT).as_posix() + "/feedback.gd"


def run(out, files):
    project = out / "project"
    for name in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = out / "profile" / name
        folder.mkdir(parents=True)
        os.environ[name] = str(folder)
    os.environ["MV66_RT01"] = out.as_posix()
    for name in files:
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if name == HUD and out.name == "before":
            target.write_bytes(subprocess.check_output(["git", "show", BEFORE + ":" + HUD], cwd=ROOT))
        else:
            shutil.copyfile(ROOT / name, target)
    sources = {name: sha(project / name) for name in files}
    write(out / "sources.json", sources)
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy"]
    execute(cmd, out, "import", ["--headless", "--import"])
    result = execute(cmd, out, "graphical", [
        "--windowed", "--resolution", "960x720", "--rendering-method", "forward_plus",
        "--rendering-driver", "d3d12", "--fixed-fps", "60", "--disable-vsync", "--single-window",
        "--quit-after", "12000", "--script", "res://" + SCRIPT, "--", "--shell-save=user://mv66_rt01/test.json"])
    report = json.loads((out / "report.json").read_text(encoding="utf8"))
    save = Path(report["save"]).resolve()
    if (report["failures"] or report["doubles"] or result["checks"] != report["checks"]
            or report["driver"] != "d3d12" or report["renderer"] != "forward_plus"
            or not save.is_relative_to(out / "profile") or sha(save) != report["save_sha256"]
            or len(report["attempts"]) != 19 or len(report["images"]) < 30
            or any(sha(out / f) != h for f, h in report["images"].items())
            or any(sha(project / p) != h for p, h in sources.items())):
        raise RuntimeError(out)
    return sources, report


def check_shift(report):
    # Preserve the two earlier HUD snapshots for a precise regression test after 00's fix.
    points = ["only_legal_tile", "only_shift_done"]
    failures = []
    for key in points:
        sample = report["watch"][key]
        if not sample["can_shift_here"] or sample["cell"] != "(0, 3)" or sample["phase"] != "idle":
            raise RuntimeError("Did not reach the shared L02 landing")
        if sample["feedback"]:
            failures.append(key)
    return dict(checks=len(points), failures=failures, status="FAIL" if failures else "PASS")


def verify_recorded_shift(out):
    receipt = json.loads((out / "comparison.json").read_text(encoding="utf8"))
    report = out / "after" / "report.json"
    if sha(report) != receipt["after"]["report"]:
        raise RuntimeError("Report digest mismatch")
    result = check_shift(json.loads(report.read_text(encoding="utf8")))
    print("L02 Shift feedback", result)
    return int(bool(result["failures"]))


def main(out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv66-rt01-") or sha(ENGINE) != PIN:
        raise ValueError("Use official Godot 4.7.2 and a fresh E:/godot/qa/mv66-rt01-* directory")
    out.mkdir(exist_ok=False)
    files = git("ls-files", "-z", "--", "project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import",
                "game", "foundation", "prototype", "experiments", "production", "tools").rstrip("\0").split("\0")
    files.extend(["tests/beta_sprint/mv64_rt01/probe.gd", "tests/beta_sprint/mv65_rt01/compare.gd", SCRIPT])
    if (ROOT / (SCRIPT + ".uid")).exists():
        files.append(SCRIPT + ".uid")
    before, old = run(out / "before", files)
    after, new = run(out / "after", files)
    if [p for p in files if before[p] != after[p]] != [HUD] or any(sha(ROOT / p) != after[p] for p in files):
        raise RuntimeError("Uncontrolled input drift")
    same = ["activity", "controls", "observed", "commits", "shift_rejections", "cues"]
    for key in same:
        if old[key] != new[key]:
            raise RuntimeError("Unexpected runtime difference in " + key)
    receipt = dict(base=BASE, previous=BEFORE, head=git("rev-parse", "HEAD"), engine=PIN,
                   runner=sha(Path(__file__)), probe=after[SCRIPT], only_changed=HUD, matched=same,
                   desktop="private CreateDesktopW", os_input=False, human_qa="NOT_RUN",
                   stderr="NOT_CAPTURED_SEPARATELY", profile="temporary", inputs=len(new["activity"]),
                   commits=new["commits"], blocked=len(new["observed"]), shift_rejections=new["shift_rejections"])
    for name, report in (("before", old), ("after", new)):
        receipt[name] = dict(checks=report["checks"], report=sha(out / name / "report.json"),
                             sources=sha(out / name / "sources.json"), shift_feedback=check_shift(report),
                             visible_after_settle=report["watch"]["visible_after_settle"])
    write(out / "comparison.json", receipt)
    print("Movement and input parity PASS. Independent L02 Shift feedback checks:")
    for name in ("before", "after"):
        print(name, receipt[name]["shift_feedback"])
    if set(receipt["after"]["shift_feedback"]["failures"]) - set(receipt["before"]["shift_feedback"]["failures"]):
        raise RuntimeError("New Shift feedback regression")


if __name__ == "__main__":
    if sys.argv[1:2] == ["--check-shift"] and len(sys.argv) == 3:
        raise SystemExit(verify_recorded_shift(Path(sys.argv[2]).resolve()))
    main(Path(sys.argv[1]).resolve())
