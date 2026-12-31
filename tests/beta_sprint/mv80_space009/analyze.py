"""Check original evidence files and create HTML galleries without editing PNGs."""
from pathlib import Path
import hashlib
import html
import json
import sys

for arg in sys.argv[1:]:
    folder = Path(arg).resolve()
    meta = json.loads((folder / "process.json").read_text("utf8"))
    report = json.loads((folder / "report.json").read_text("utf8"))
    assert meta["passed"] and meta["exit"] == 0 and not report["failures"]
    assert not meta["source_drift"] and not meta["diagnostics"]
    frames = report["frames"]
    files = {}
    for f in frames:
        assert Path(f["file"]).name == f["file"]
        assert hashlib.sha256((folder / f["file"]).read_bytes()).hexdigest() == f["sha256"]
        assert f["file"] not in files
        files[f["file"]] = f
    identical = 0
    if len(frames) == 104:
        maps = ["world_shift_gate_lab", "orientation_loop_lab", "face_lock_lab",
                "perspective_fork_lab", "rubik_spatial_puzzle_01"]
        shifting = {maps[0], maps[2], maps[4]}
        expected = {(m, s, int(s != "spawn" and m in shifting), q, v)
                    for m in maps for s in (["spawn", "shift", "goal"] if m in shifting else ["spawn", "goal"])
                    for q in range(4) for v in ["before", "after"]}
        assert {(f["map"], f["stage"], f["world"], f["q"], f["variant"]) for f in frames} == expected
        for f in frames:
            if f["variant"] != "before":
                continue
            other = files[f["file"].replace("_before.png", "_after.png")]
            assert all(f[k] == other[k] for k in ["map", "stage", "world", "q"])
            identical += int(f["sha256"] == other["sha256"])
        if meta["renderer"] == "forward_plus":
            assert identical == 52, "Explicit defaults must preserve the established Forward+ picture"
        case = files["face_lock_lab_spawn_w0_q3_after.png"]
        assert case["dark_pixels"] == 0
    if "cold.png" in files:
        assert files["cold.png"]["sha256"] == files["reset.png"]["sha256"]
        assert files["cold.png"]["sha256"] == files["after_chapter_one_lighting.png"]["sha256"]
    if len(frames) == 2 and "samples" in frames[0]:
        assert all(not s["black"] for s in frames[1]["samples"])
        if meta["renderer"] == "gl_compatibility":
            assert all(s["black"] for s in frames[0]["samples"][:2])
        else:
            assert frames[0]["sha256"] == frames[1]["sha256"]
    entries = []
    for f in frames:
        name = html.escape(f["file"], quote=True)
        entries.append(f'<figure><figcaption>{name}</figcaption><a href="{name}"><img loading="lazy" src="{name}" alt="{name}"></a></figure>')
    page = '<!doctype html><meta charset="utf-8"><title>MV80 lighting evidence</title><style>body{background:#17292b;color:#e1e6e5;font:15px sans-serif;margin:24px}main{display:grid;grid-template-columns:repeat(2,minmax(360px,1fr));gap:16px}figure{margin:0}img{width:100%}figcaption{margin:8px 0}</style>'
    page += '<h1>MV80 / ' + html.escape(meta["renderer"]) + '</h1><p>Original native PNGs; click to inspect full size. Test-only comparisons; not production integration acceptance.</p><main>'
    (folder / "gallery.html").write_text(page + "".join(entries) + "</main>", encoding="utf8")
    summary = {"folder": str(folder), "checks": meta["checks"], "frames": len(frames),
               "identical_pairs": identical, "sha256_verified": True, "human_qa": "NOT_RUN"}
    (folder / "analysis.json").write_text(json.dumps(summary, indent=2), encoding="utf8")
    print(json.dumps(summary))
