"""Run native hint checks in an isolated headless dependency-only project."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

ROOT = Path(__file__).resolve().parents[3]
SCRIPTS = {
    "hints": "tests/beta_sprint/mv30_content06/test_hints.gd",
    "p01": "tests/gameplay/test_p01_state.gd",
    "batch02": "tests/beta_sprint/content_batch_02/test_state.gd",
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--case", choices=SCRIPTS, required=True)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    out = args.out.resolve()
    if not out.is_relative_to(Path("E:/godot/qa").resolve()) or not out.name.startswith("mv30-content06-"):
        raise ValueError("Use a new E:/godot/qa/mv30-content06-* directory")
    out.mkdir(parents=True, exist_ok=False)
    project = out / "project"
    project.mkdir()
    pending = [SCRIPTS[args.case]]
    for batch in ("batch_01", "batch_02"):
        pending.extend(p.relative_to(ROOT).as_posix() for p in (ROOT / "game/levels/mutsumi" / batch).glob("*.tres"))
    # Existing Batch02 checks require scene existence, not instantiation.
    pending.extend(f"game/levels/mutsumi/batch_02/{name}.tscn" for name in ("l04_borrowed_path", "l05_gate_home"))
    consumed = {}
    while pending:
        relative = pending.pop()
        if relative in consumed or relative.endswith("/"):
            continue
        source = ROOT / relative
        if not source.is_file():
            raise FileNotFoundError(relative)
        raw = source.read_bytes()
        target = project / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)
        consumed[relative] = hashlib.sha256(raw).hexdigest()
        if source.suffix in (".gd", ".tres"):
            pending.extend(re.findall(r'''res://([^\s"']+)''', raw.decode("utf-8")))
    (project / "project.godot").write_text('config_version=5\n[application]\nconfig/name="MV30 Content06 isolated hint tests"\n', encoding="utf-8")
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA"):
        profile = out / "profile" / key
        profile.mkdir(parents=True)
        env[key] = str(profile)
    command = [str(args.godot.resolve()), "--headless", "--path", str(project), "--script", "res://" + SCRIPTS[args.case], "--", "--evidence-dir=" + str(out)]
    start = time.time()
    with (out / "stdout.log").open("wb") as stdout, (out / "stderr.log").open("wb") as stderr:
        process = subprocess.Popen(command, env=env, stdout=stdout, stderr=stderr,
                                   creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)
        timed_out = False
        try:
            code = process.wait(timeout=90)
        except subprocess.TimeoutExpired:
            process.kill()
            code = process.wait()
            timed_out = True
    stdout = (out / "stdout.log").read_text(encoding="utf-8", errors="replace")
    stderr = (out / "stderr.log").read_text(encoding="utf-8", errors="replace")
    record = {"case": args.case, "pid": process.pid, "exit": code, "timeout": timed_out,
              "elapsed_seconds": time.time() - start, "command": command,
              "source_head": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "engine_sha256": hashlib.sha256(args.godot.read_bytes()).hexdigest(),
              "consumed_sha256": consumed, "stdout_sha256": hashlib.sha256((out / "stdout.log").read_bytes()).hexdigest(),
              "stderr_sha256": hashlib.sha256((out / "stderr.log").read_bytes()).hexdigest()}
    (out / "process.json").write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(stdout)
    if stderr:
        print(stderr)
    print(json.dumps({"case": args.case, "pid": process.pid, "exit": code, "out": str(out)}))
    raise SystemExit(code if code else int(timed_out or "SCRIPT ERROR:" in stderr or "ERROR:" in stderr or "FAIL:" in stderr))


if __name__ == "__main__":
    main()
