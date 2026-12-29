"""Read-only production audit. Only fresh external evidence and isolated profiles are written."""
import argparse, datetime, hashlib, json, os, pathlib, re, shutil, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument("case", choices=["runtime_feedback", "formal_feedback", "cardinal_queries"])
p.add_argument("--evidence", required=True, type=pathlib.Path)
p.add_argument("--godot", default="E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe", type=pathlib.Path)
p.add_argument("--font-cache", type=pathlib.Path, help="Reuse only the two already imported approved fonts; never import or overwrite different cache bytes")
a = p.parse_args()
out = a.evidence.resolve()
if out.parent != pathlib.Path("E:/godot/qa") or not out.name.startswith("mv30-rt01-"):
    p.error("Evidence must be a fresh E:/godot/qa/mv30-rt01-* directory")
out.mkdir(exist_ok=False)
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
cache_receipt = []
if a.case == "formal_feedback":
    for font in ["NotoSansSC", "NotoSerifSC"]:
        descriptor = ROOT / ("production/ui/beta_shell_01/fonts/"+font+".ttf.import")
        match = re.search(r'^path="res://(\.godot/imported/[^"/]+\.fontdata)"$', descriptor.read_text(encoding="utf-8"), re.M)
        if not match: p.error("Unexpected approved font import descriptor")
        target = ROOT / match.group(1)
        source = a.font_cache / target.name if a.font_cache else target
        if not source.is_file(): p.error("Formal HUD requires existing approved font cache; pass --font-cache <existing .godot/imported>")
        if target.exists() and sha(target) != sha(source): p.error("Refusing to replace different existing font cache")
        if not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
        cache_receipt.append({"source":str(source),"target":str(target),"sha256":sha(target),"descriptor_sha256":sha(descriptor)})
files = subprocess.check_output(["git", "ls-files", "--cached", "--others", "--exclude-standard", "--", "foundation", "game", "experiments", "project.godot", "production/experimental/game_feel_01/audio", "production/ui/beta_shell_01/fonts", "tests/beta_sprint/mv30_rt01"], cwd=ROOT).decode().splitlines()
sources = {name: sha(ROOT / name) for name in sorted(set(files)) if (ROOT / name).is_file()}
env = os.environ.copy()
for key, folder in {"APPDATA":"p/r", "LOCALAPPDATA":"p/l", "TEMP":"p/t", "TMP":"p/t"}.items():
    path = out / folder
    path.mkdir(parents=True, exist_ok=True)
    env[key] = str(path)
env["MV30_EVIDENCE"] = str(out)
command = [str(a.godot), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT), "--max-fps", "60", "--quit-after", "12000", "--script", "res://tests/beta_sprint/mv30_rt01/"+a.case+".gd"]
record = {"head": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT).decode().strip(), "command":command, "engine_sha256":sha(a.godot), "sources_sha256":sources, "font_cache":cache_receipt, "started_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(), "mode":"HEADLESS_FORMAL_INTERFACES_NOT_HUMAN_QA", "guard":"cooperative script deadline + normal frame limit; no forced kill"}
with (out/"stdout.log").open("wb") as stdout, (out/"stderr.log").open("wb") as stderr:
    proc = subprocess.Popen(command, cwd=ROOT, env=env, stdout=stdout, stderr=stderr, creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    record["pid"] = proc.pid
    (out/"process.json").write_text(json.dumps(record,indent=2)+"\n",encoding="utf-8")
    record["exit_code"] = proc.wait()
record["finished_utc"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
record["source_drift"] = [name for name,digest in sources.items() if not (ROOT/name).is_file() or sha(ROOT/name)!=digest]
record["cache_drift"] = [c["target"] for c in cache_receipt if sha(pathlib.Path(c["target"]))!=c["sha256"]]
summary = json.loads((out/"report.json").read_text(encoding="utf-8")) if (out/"report.json").is_file() else {"checks":0,"failures":["No completed report"]}
record.update({key:summary[key] for key in ["checks","failures"]})
record["stderr_bytes"] = (out/"stderr.log").stat().st_size
record["status"] = "PASS" if record["exit_code"]==0 and record["checks"]>0 and not record["failures"] and not record["source_drift"] and not record["cache_drift"] and record["stderr_bytes"]==0 else "FAILED"
(out/"process.json").write_text(json.dumps(record,indent=2)+"\n",encoding="utf-8")
print(record["status"],record["checks"],"checks",record["failures"],"exit",record["exit_code"],"stderr",record["stderr_bytes"],"PID",proc.pid)
print("Evidence:",out)
if record["stderr_bytes"]: print((out/"stderr.log").read_text(encoding="utf-8",errors="replace")[-4000:])
sys.exit(0 if record["status"]=="PASS" else 1)
