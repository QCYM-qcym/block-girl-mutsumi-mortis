"""Capture both resolutions and optionally compare with a prior immutable run."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageStat

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent / "mv30_space009"))
from run_isolated import isolated

ENGINE = Path("E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe")
PIN = "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424"
SIZES = {"960x720": (960, 720), "1920x1080": (1920, 1080)}
SCRIPT = "tests/beta_sprint/mv60_quality03/capture.gd"
TAGS = ["menu0", "menu1", "selection"]
for level, steps in [("S01", 3), ("S05", 8), ("L01", 0), ("L04", 0)]:
    TAGS.extend([level+"_start", level+"_pause"])
    TAGS.extend(f"{level}_step{i}" for i in range(1, steps))
    TAGS.append(level+("_result" if steps else "_inner"))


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


def capture(out):
    require(digest(ENGINE) == PIN, "unexpected Godot binary")
    project = out / "project"
    inputs = {}
    paths = subprocess.check_output(["git", "ls-files", "-z", "--", "game", "foundation", "prototype",
        "experiments", "production", "tools", "project.godot", "default_bus_layout.tres", "icon.svg",
        "icon.svg.import"], cwd=ROOT).decode().strip("\0").split("\0")
    for name in paths + [SCRIPT, "tests/beta_sprint/mv48_art05/audit.gd"]:
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, target)
        inputs[name] = digest(target)
    write(out / "inputs.json", inputs)
    meta = dict(engine=PIN, head=subprocess.check_output(["git","rev-parse","HEAD"], cwd=ROOT,text=True).strip(),
                launcher=digest(Path(__file__)), inputs=digest(out/"inputs.json"), passed=False, runs={})
    profile(out)
    cmd = [str(ENGINE), "--path", str(project), "--audio-driver", "Dummy"]
    meta["import_exit"] = isolated(cmd + ["--headless", "--import", "--log-file", str(out/"import.log")], project, 240)
    meta["import_notes"] = re.findall(r"^.*(?:ERROR:|WARNING:).*$", (out/"import.log").read_text(encoding="utf8"), re.M)
    write(out/"manifest.json", meta)
    require(not meta["import_exit"] and all("ImageLoaderSVG:" in x or "icons_source.svg" in x for x in meta["import_notes"]), "import failed")
    for size in SIZES:
        base = out / size
        folder = base / "forward_plus"
        folder.mkdir(parents=True)
        profile(base)
        os.environ.update(ART05=folder.as_posix(), MV60_SIZE=size)
        args = cmd + ["--fixed-fps","60","--disable-vsync","--rendering-method","forward_plus",
                      "--rendering-driver","d3d12","--quit-after","4200","--script","res://"+SCRIPT,
                      "--log-file",str(folder/"run.log")]
        code = isolated(args, project, 180)
        log = (folder/"run.log").read_text(encoding="utf8", errors="replace")
        errors = re.findall(r"^.*(?:ERROR:|WARNING:|FAIL:).*$", log, re.M)
        meta["runs"][size] = dict(args=args, exit=code, errors=errors, log=digest(folder/"run.log"))
        write(out/"manifest.json", meta)
        require(not code and not errors and "AUDIT_DONE" in log, str(folder/"run.log"))
        report = read(folder/"shots.json")
        require(report["size"] == size and report["display"] == "Windows" and report["method"] == "forward_plus"
                and report["driver"] == "d3d12" and Path(report["user_dir"]).resolve().is_relative_to(base/"profile"), "wrong environment")
        meta["runs"][size].update(pid=report["pid"], shots=digest(folder/"shots.json"))
        write(out/"manifest.json", meta)
        print(size, len(report["records"]), flush=True)
    require(all(digest(ROOT/n) == h and (n.endswith(".import") or digest(project/n) == h)
                for n,h in inputs.items()), "source drift")
    write(out/"manifest.json", meta)
    return meta


def verify(folder, size, meta):
    shots = folder / size / "forward_plus"
    report = shots / "shots.json"
    require(meta["engine"] == PIN and digest(report) == meta["runs"][size]["shots"], "receipt mismatch")
    records = read(report)["records"]
    require([r["tag"] for r in records] == TAGS, "incomplete or reordered checkpoints")
    require(set(p.stem for p in shots.glob("*.png")) == set(TAGS), "unexpected frame inventory")
    require(len({r["sha256"] for r in records[:3]}) == 3, "menu images did not change")
    for r in records:
        file = shots / (r["tag"]+".png")
        require(digest(file) == r["sha256"], f"modified {file}")
        with Image.open(file) as img:
            require(img.size == SIZES[size] and img.format == "PNG", f"wrong frame {file}")
            require(len(img.convert("RGB").resize((60,40)).getcolors(2400)) > 16, f"empty frame {file}")
    return records


def image_at(root, size, tag):
    with Image.open(root / size / "forward_plus" / (tag+".png")) as im:
        return im.convert("RGB")


def overview(out, size):
    w = 360
    h = round(w * SIZES[size][1] / SIZES[size][0])
    sheet = Image.new("RGB",(w*4,(h+24)*6),"#10262a")
    draw = ImageDraw.Draw(sheet)
    for i, tag in enumerate(TAGS):
        x, y = i%4*w, i//4*(h+24)
        draw.text((x+7,y+5),size+"   "+tag,fill="#c8e6df")
        sheet.paste(image_at(out,size,tag).resize((w,h),Image.Resampling.LANCZOS),(x,y+24))
    sheet.save(out / (size+".jpg"), quality=92)


def compare(out, baseline, size, records):
    old = read(baseline / "manifest.json")
    require(old["passed"], "incomplete baseline")
    previous = verify(baseline,size,old)
    results = []
    target = out / size / "changes"
    target.mkdir()
    for a,b in zip(previous,records):
        tag = b["tag"]
        left, right = (image_at(parent,size,tag) for parent in (baseline,out))
        delta = ImageChops.difference(left,right)
        box = delta.getbbox()
        same_state = all(a[k] == b[k] for k in ("world","id","screen","state"))
        mask = ImageChops.lighter(ImageChops.lighter(*delta.split()[:2]),delta.split()[2])
        results.append(dict(tag=tag, same_state=same_state, bbox=box,
                            mean_abs_rgb=ImageStat.Stat(delta).mean,
                            changed_pixels=left.width*left.height-mask.histogram()[0]))
        if box or not same_state:
            w,h = left.size
            strip = Image.new("RGB",(w*3,h))
            for col, img in enumerate([left,right,delta.point(lambda v: min(255,v*4))]):
                strip.paste(img,(col*w,0))
            strip.save(target / (tag+".png"))
    write(target / "metrics.json", results)
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out",type=Path)
    parser.add_argument("--baseline",type=Path)
    args = parser.parse_args()
    out = args.out.resolve()
    require(out.parent == Path("E:/godot/qa") and out.name.startswith("mv60-quality03-"), "fresh QA directory")
    out.mkdir()
    meta = capture(out)
    if args.baseline:
        meta["baseline"] = str(args.baseline.resolve())
    for size in SIZES:
        records = verify(out,size,meta)
        overview(out,size)
        if args.baseline:
            diffs = compare(out,args.baseline,size,records)
            meta["runs"][size]["state_drift"] = [r["tag"] for r in diffs if not r["same_state"]]
            meta["runs"][size]["changed"] = [r["tag"] for r in diffs if r["bbox"]]
    meta["passed"] = not any(run.get("state_drift") for run in meta["runs"].values())
    write(out/"manifest.json",meta)
    require(meta["passed"],"state mismatch, inspect changes/metrics.json")


if __name__ == "__main__":
    main()
