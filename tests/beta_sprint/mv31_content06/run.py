"""Windows isolated L06 acceptance. Run from any directory with Python 3.10+."""
import hashlib
import json
import os
import subprocess
import uuid
from pathlib import Path

root = Path(__file__).resolve().parents[3]
engine = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
qa = Path("E:/godot/qa") / ("mv31-content06-" + uuid.uuid4().hex[:10])
project = qa / "project"
project.mkdir(parents=True)
print(qa, flush=True)
profile = qa / "profile"
profile.mkdir()
env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile))
startup = subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0


def git(*args):
    return subprocess.check_output(["git", "-C", root, *args]).decode().strip()


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(name, *args):
    out = qa / name
    out.mkdir()
    cmd = [str(engine), "--path", str(project), "--audio-driver", "Dummy", *args]
    with (out / "stdout.log").open("wb") as stdout, (out / "stderr.log").open("wb") as stderr:
        proc = subprocess.Popen(cmd, stdout=stdout, stderr=stderr, env=env,
                                startupinfo=startup, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            code = proc.wait(timeout=240)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
            raise
    logs = [(out / f).read_text("utf8", errors="replace") for f in ("stdout.log","stderr.log")]
    record = dict(pid=proc.pid, command=cmd, exit=code)
    (out / "process.json").write_text(json.dumps(record, indent=2), "utf8")
    print(name, proc.pid, code, logs[0][-550:], logs[1][:1200], flush=True)
    if code or "ERROR:" in "".join(logs) or "4.7.2.stable" not in logs[0]:
        raise RuntimeError(name)
    if name != "import":
        report = json.loads((out / "report.json").read_text("utf8"))
        assert report["pid"] == proc.pid and not report["failures"]
        return report


paths = ["project.godot", "icon.svg", "icon.svg.import", "default_bus_layout.tres",
         "production", "game", "foundation", "prototype", "experiments", "addons",
         "docs/beta-sprint/l06-preproduction/CANDIDATE.json",
         "tests/beta_sprint/l06_preproduction/validate_design.gd", "tests/beta_sprint/mv31_content06"]
manifest = {}
for rel in git("-c","core.quotepath=false","ls-files","--cached","--others","--exclude-standard","--",*paths).splitlines():
    target = project / rel
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_bytes((root / rel).read_bytes())
    manifest[rel] = sha(target)
(qa / "sources.json").write_text(json.dumps(dict(head=git("rev-parse","HEAD"),engine=sha(engine),
                                                   files=manifest),indent=2,ensure_ascii=False),"utf8")
run("import", "--headless", "--editor", "--import")
tests = "res://tests/beta_sprint/mv31_content06/"
unit = run("content","--headless","--script",tests+"test_content.gd","--","--evidence-dir="+str(qa/"content"))
assert unit["topology"]["solvable"] == unit["topology"]["reachable"] == 148
real = run("graphical","--position","-32000,-32000","--resolution","1280x900","--fixed-fps","60",
           "--max-fps","120","--disable-vsync","--script",tests+"test_playthrough.gd","--",
           "--graphical","--evidence-dir="+str(qa/"graphical"))
assert real["completion_events"] == 4 and len(real["routes"]) == 4 and real["graphical"]
assert all(r["goal"] for r in real["routes"])
for path, digest in real["source_hashes"].items():
    assert digest == manifest[path.removeprefix("res://")], path
for rel, digest in manifest.items():
    assert sha(root / rel) == digest, rel
    if rel.endswith((".gd",".tscn",".tres",".json")):
        assert sha(project / rel) == digest, rel
captures = {s["file"]:sha(qa / "graphical" / s["file"]) for s in real["screenshots"]}
assert len(captures) >= 34
(qa / "screenshots.json").write_text(json.dumps(captures, indent=2),"utf8")
print("Verified",unit["checks"],real["checks"],len(captures),"screenshots")
