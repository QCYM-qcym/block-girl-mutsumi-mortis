"""Run the same MV64 input cases against the pinned baseline and current GridMovement."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / name) for name in ("mv30_quality03", "mv30_space009")]
from runner import ROOT, ENGINE, git, sha, write
from run_isolated import isolated

BASE = "ebd95c0dd83a457da30b822f48e5f7c0c2306cf0"
PIN = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
MOVE = "prototype/perspective/grid_movement.gd"
SUITE = HERE.relative_to(ROOT).as_posix()
UNITS = {
    "signal": SUITE + "/test_move_blocked.gd",
    "p01": "tests/gameplay/test_p01_state.gd",
    "batch01": "tests/playtest/test_batch_01_state.gd",
    "batch02": "tests/beta_sprint/content_batch_02/test_state.gd",
    "native_roll": "tests/beta_sprint/game_feel_owner_03/test_native_roll.gd",
}


def execute(cmd, dest, name, args):
    log = dest / (name + ".log")
    code = isolated(cmd + ["--log-file", str(log)] + args, dest / "project", 240)
    text = log.read_text(encoding="utf8")
    issues = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", text, re.M)
    result = dict(exit=code, issues=issues)
    if name != "import":
        match = re.search(r"(\d+) checks|checks=(\d+)", text)
        result["checks"] = int(match.group(1) or match.group(2)) if match else 0
    write(dest / (name + ".json"), result)
    print(dest.name, name, result, flush=True)
    if code or issues or result.get("checks", 1) == 0:
        raise RuntimeError(log)
    return result


def run(dest, files):
    project = dest / "project"
    for var in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = dest / "profile" / var
        folder.mkdir(parents=True)
        os.environ[var] = str(folder)
    os.environ["MV65_RT01"] = dest.as_posix()
    for name in files:
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if name == MOVE and dest.name == "baseline":
            target.write_bytes(subprocess.check_output(["git", "show", BASE + ":" + MOVE], cwd=ROOT))
        else:
            shutil.copyfile(ROOT / name, target)
    sources = {p: sha(project / p) for p in files}
    write(dest / "sources.json", sources)
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy"]
    execute(cmd, dest, "import", ["--headless", "--import"])
    if dest.name == "candidate":
        for name, script in UNITS.items():
            stage = dest / name
            stage.mkdir()
            execute(cmd, dest, name, ["--headless", "--quit-after", "1800", "--script", "res://" + script,
                                      "--", "--evidence-dir=" + stage.as_posix(), "--execution-head=" + git("rev-parse", "HEAD")])
    execute(cmd, dest, "graphical", ["--windowed", "--resolution", "960x720", "--rendering-method", "forward_plus",
                                     "--rendering-driver", "d3d12", "--fixed-fps", "60", "--disable-vsync", "--single-window",
                                     "--quit-after", "12000", "--script", "res://" + SUITE + "/compare.gd"])
    report = json.loads((dest / "report.json").read_text(encoding="utf8"))
    if (report["failures"] or report["doubles"] or report["driver"] != "d3d12" or report["renderer"] != "forward_plus"
            or not Path(report["save"]).resolve().is_relative_to(dest / "profile")
            or len(report["attempts"]) != 19 or len(report["images"]) != 22 or len(report["activity"]) != 176
            or any(sha(dest / f) != h for f, h in report["images"].items())
            or any(sha(project / p) != h for p, h in sources.items())):
        raise RuntimeError(dest)
    return sources, report


def main(out):
    if out.parent != Path("E:/godot/qa") or not out.name.startswith("mv65-rt01-") or sha(ENGINE) != PIN:
        raise ValueError("Use pinned Godot 4.7.2 and a fresh E:/godot/qa/mv65-rt01-* directory")
    out.mkdir(exist_ok=False)
    files = git("ls-files", "-z", "--", "project.godot", "default_bus_layout.tres", "icon.svg", "icon.svg.import",
                "game", "foundation", "prototype", "experiments", "production", "tools").rstrip("\0").split("\0")
    files.extend(["tests/beta_sprint/mv64_rt01/probe.gd", "tests/beta_sprint/game_feel_owner_03/capture_identity.gd",
                  SUITE + "/compare.gd", *UNITS.values()])
    files.extend(p.relative_to(ROOT).as_posix() for p in HERE.glob("*.gd.uid"))
    source, before = run(out / "baseline", files)
    changed, after = run(out / "candidate", files)
    if [p for p in files if source[p] != changed[p]] != [MOVE] or any(sha(ROOT / p) != changed[p] for p in files):
        raise RuntimeError("Unexpected source drift")
    for field in ("activity", "attempts", "controls", "commits", "shift_rejections", "cues"):
        if before[field] != after[field]:
            raise RuntimeError("MV64 mismatch in " + field)
    result = dict(base=BASE, engine=PIN, head=git("rev-parse", "HEAD"), launcher=sha(Path(__file__)),
                  baseline=source[MOVE], candidate=changed[MOVE], input_events=len(after["activity"]),
                  blocked=len(after["observed"]), original_checks=before["checks"], candidate_checks=after["checks"],
                  commits=after["commits"], same_input_and_results=True, desktop="private", os_input=False,
                  profile="temporary", human_qa="NOT_RUN", stderr="NOT_CAPTURED_SEPARATELY")
    write(out / "comparison.json", result)
    print(result)


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
