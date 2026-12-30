"""Isolated presentation_goal regression, adapted from mv70_quality03."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys



sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent / "mv30_space009"))
from run_isolated import isolated

ENGINE = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
PIN = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
SCRIPT = "tests/beta_sprint/mv72_quality03/sample.gd"
def digest(p):
    with p.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(p, data):
    p.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf8")


def read(p):
    return json.loads(p.read_bytes())


def require(valid, reason):
    if not valid:
        raise RuntimeError(reason)


def profile(folder):
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        path = folder / "profile" / key
        path.mkdir(parents=True)
        os.environ[key] = str(path)


OLD = "d0d412fbbb6c81802204ded1aca32b60bd887dcb"

def capture(out, mode):
    out.mkdir()
    changed = subprocess.check_output(["git","diff","--name-only",OLD,"HEAD","--","game","experiments","foundation","production","prototype","tools","project.godot"],cwd=ROOT,text=True).splitlines()
    require(len(changed)==4 and all(n.endswith(".gd") for n in changed), "expected only goal patch")
    require(digest(ENGINE) == PIN, "unexpected Godot binary")
    project = out / "project"
    inputs = {}
    paths = subprocess.check_output(["git", "ls-files", "-z", "--", "game", "foundation", "prototype",
        "experiments", "production", "tools", "project.godot", "default_bus_layout.tres", "icon.svg",
        "icon.svg.import"], cwd=ROOT).decode().strip("\0").split("\0")
    for name in paths + [SCRIPT,"tests/beta_sprint/spatial_formal/shell_lifecycle.gd",
                          "tests/playtest/test_batch_01_runtime.gd",
                          "tests/beta_sprint/shell_batch_02/delivered_routes.json"]:
        # Match the export tool: skip the unused dimensionless SVG symbol sheet.
        if name in ("production/ui/beta_shell_01/icons_source.svg", "production/ui/beta_shell_01/icons_source.svg.import"):
            continue
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if mode=="old" and name in changed:
            target.write_bytes(subprocess.check_output(["git","show",OLD+":"+name],cwd=ROOT))
        else:
            shutil.copyfile(ROOT / name, target)
        if name=="foundation/rules/goal_evaluator.gd":
            src=target.read_text(encoding="utf8")
            sig="static func is_goal(level: Dictionary, state: Dictionary) -> Dictionary:"
            require(src.count(sig)==1,"counter anchor")
            target.write_bytes(src.replace(sig,"static var calls := 0\n"+sig+"\n\tcalls += 1").encode())
        inputs[name] = digest(target)
    write(out / "inputs.json", inputs)
    meta = dict(engine=PIN, head=subprocess.check_output(["git","rev-parse","HEAD"], cwd=ROOT,text=True).strip(),
                launcher=digest(Path(__file__)), inputs=digest(out/"inputs.json"), passed=False, runs={})
    profile(out)
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy"]
    meta["import_exit"] = isolated(cmd + ["--headless", "--import", "--log-file", str(out/"import.log")], project, 240)
    meta["import_notes"] = re.findall(r"^.*(?:ERROR:|WARNING:).*$", (out/"import.log").read_text(encoding="utf8"), re.M)
    write(out/"manifest.json", meta)
    require(not meta["import_exit"] and not meta["import_notes"], "import failed")
    if mode in ("old","new"):
        size, driver = "forward_plus","d3d12"
        base = out / "run"
        folder = base / "capture"
        folder.mkdir(parents=True)
        profile(base)
        os.environ.update(MV72=mode,ART05=folder.as_posix())
        args = cmd + ["--fixed-fps","60","--disable-vsync","--rendering-method",size,
                      "--rendering-driver",driver,"--quit-after","18000","--script","res://"+SCRIPT,
                      "--log-file",str(folder/"run.log")]
        code = isolated(args, project, 320)
        log = (folder/"run.log").read_text(encoding="utf8", errors="replace")
        errors = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
        meta["runs"][mode] = dict(args=args, exit=code, errors=errors, log=digest(folder/"run.log"))
        write(out/"manifest.json", meta)
        require(not code and not errors and "AUDIT_DONE" in log, str(folder/"run.log"))
        report = read(folder/"shots.json")
        require(report["display"] == "Windows" and report["method"] == size
                and report["driver"] == driver and Path(report["user_dir"]).resolve().is_relative_to(base/"profile"), "wrong environment")
        require(not report["failures"] and report["checks"] > 0 and len(report["rows"]) >= 30,
                "incomplete goal checks")
        for row in report["rows"]:
            if "sha" not in row: continue
            require(digest(folder / (row["label"] + ".png")) == row["sha"], "image drift")
        meta["runs"][mode].update(pid=report["pid"], shots=digest(folder/"shots.json"))
        write(out/"manifest.json", meta)
        print(mode, len(report["rows"]), flush=True)
    require(all((n.endswith(".import") or digest(project/n) == h)
                for n,h in inputs.items()), "source drift")
    meta["passed"] = True
    write(out/"manifest.json", meta)
    return report



if __name__ == "__main__":
    out = Path(sys.argv[1]).resolve()
    require(out.parent == Path("E:/godot/qa") and out.name.startswith("mv72-quality03-"), "fresh QA directory")
    out.mkdir()
    reports = [capture(out/m,m) for m in ("old","new")]
    groups = {}
    for version, report in zip(("old","new"),reports):
        sessions = {}
        for row in report["rows"]:
            scope = row["scope"]
            for key in ("session_id","level_run_id"):
                raw = scope[key]
                scope[key] = sessions.setdefault(raw,len(sessions))
            row.pop("sha",None)
            calls = row.pop("calls")
            group = groups.setdefault(row["id"],{"old":0,"new":0})
            group[version] += calls
    write(out/"counts.json",groups)
    print(groups)
    require(reports[0]["rows"]==reports[1]["rows"],"snapshot drift")
    require(len(groups)==5 and all(g["new"]<g["old"] for g in groups.values()),"no reduction")
    print("matched")
