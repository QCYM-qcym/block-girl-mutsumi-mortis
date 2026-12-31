"""Repeat MV60 Pack12's real Shell exit on a freshly exported PCK."""
import json
from pathlib import Path
import shutil
import sys

sys.dont_write_bytecode = True
here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / "mv60_pack12"))
import run as pack


def repeat(build, label, count, mode="pause", level="spatial_face_lock_lab", cadence="fixed"):
    if not label.isalnum() or count < 1 or mode not in ("pause", "pause_wait", "pause_resume", "play", "pause_cycles"):
        raise ValueError("Check label, count and exit mode")
    if pack.digest(pack.ENGINE) != "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424":
        raise ValueError("Unexpected engine")
    out = Path("E:/godot/qa") / ("mv61-audio11-" + label)
    out.mkdir()
    pck = out / pack.PACK.name
    shutil.copyfile(build / "trial" / pck.name, pck)
    digest = pack.digest(pck)
    if digest != json.loads((build / "files.json").read_text())[pck.name]:
        raise ValueError("PCK changed")
    probe = (pack.HERE / "exit.gd").read_text(encoding="utf8")
    probe = probe.replace("mv60-pack12-", "mv61-audio11-")
    probe = probe.replace("scene.pause_game()", 'print("PAUSE_FRAME ", Engine.get_process_frames())\n\t\t\t\tscene.pause_game()')
    probe = probe.replace('print("REQUEST")', 'print("REQUEST ", Engine.get_process_frames())')
    if cadence == "sweep":
        probe = probe.replace("for frame in 30:", "for frame in (24 + int(args[3])):")
    elif cadence == "frame39":
        probe = probe.replace("for frame in 30:", "for frame in 25:")
    elif cadence != "fixed":
        raise ValueError("Expected fixed, sweep or frame39")
    (out / "exit.gd").write_text(probe, encoding="utf8")
    rows = []
    report = dict(build=json.loads((build/"origin.json").read_text())["commit"],
                  pck=digest, cadence=cadence, mode=mode, level=level, rows=rows)
    for i in range(count):
        name = "case" + str(i)
        code = pack.isolated([sys.executable, "-B", str(pack.HERE / "run.py"),
                              "--child", name, mode, pack.SHELL, level, str(i)], out, 60)
        row = pack.inspect(out / name)
        log = (out / (name+".stdout")).read_text(encoding="utf8", errors="replace")
        frames = [line.split()[-1] for line in log.splitlines() if line.startswith(("PAUSE_FRAME ", "REQUEST "))]
        row.update(exit=code, frames=frames)
        row["complete"] = (not code and not row["errors"] and "GRACEFUL_END" in row["events"]
                           and (mode != "pause" or (len(frames)==2 and frames[0]==frames[1])))
        if level == "spatial_face_lock_lab" and mode == "pause":
            row["complete"] &= sorted(v[0] for v in row["voices"]) == ["music_inner", "music_surface"]
        rows.append(row)
        (out / "results.json").write_text(json.dumps(report, indent=2))
        print(name, code, frames, len(row["leaks"]), row["exact_ids"], flush=True)
        if not row["complete"]:
            sys.exit(2)
    if any(row["leaks"] or row["stderr"] for row in rows):
        sys.exit(1)


if __name__ == "__main__":
    repeat(Path(sys.argv[1]), sys.argv[2], int(sys.argv[3]), *sys.argv[4:])
