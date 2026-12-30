"""Validate saved evidence and build a gallery of untouched source PNGs."""
from pathlib import Path
import hashlib
import html
import json
import sys

MAPS = ["world_shift_gate_lab", "orientation_loop_lab", "face_lock_lab",
        "perspective_fork_lab", "rubik_spatial_puzzle_01"]
STAGES = {m: ["spawn", "goal"] for m in MAPS}
for m in [MAPS[0], MAPS[2], MAPS[4]]:
    STAGES[m] = ["spawn", "shift", "goal"]

for argument in sys.argv[1:]:
    folder = Path(argument).resolve()
    meta = json.loads((folder / "process.json").read_text("utf8"))
    report = json.loads((folder / "report.json").read_text("utf8"))
    assert meta["passed"] and meta["exit"] == 0
    assert not meta["diagnostics"] and not meta["source_drift"] and not report["failures"]
    frames = report["frames"]
    paired = "variant" in frames[0]
    assert len(frames) == (104 if paired else 52)
    indexed = {}
    for frame in frames:
        name = frame["file"]
        assert Path(name).name == name
        assert hashlib.sha256((folder / name).read_bytes()).hexdigest() == frame["sha256"]
        key = (frame["map"], frame["stage"], frame["q"], frame.get("variant", "baseline"))
        assert key not in indexed
        indexed[key] = frame
    rows, unchanged_controls = [], 0
    for number, map_id in enumerate(MAPS, 1):
        for stage in STAGES[map_id]:
            for q in range(4):
                variants = ["before", "after"] if paired else ["baseline"]
                cells = []
                for variant in variants:
                    frame = indexed[(map_id, stage, q, variant)]
                    expected_world = int(stage != "spawn" and map_id in [MAPS[0], MAPS[2], MAPS[4]])
                    assert frame["world"] == expected_world
                    name = html.escape(frame["file"], quote=True)
                    cells.append(f'<figure><figcaption>{variant}</figcaption><a href="{name}"><img loading="lazy" src="{name}" alt="{name}"></a></figure>')
                if paired and map_id in [MAPS[1], MAPS[3]]:
                    a, b = (indexed[(map_id, stage, q, v)] for v in variants)
                    assert not a["labels"] and not b["labels"]
                    assert a["sha256"] == b["sha256"], "no-gate negative control changed"
                    unchanged_controls += 1
                rows.append(f'<section><h2>S{number:02} {stage} q{q}</h2><div>{"".join(cells)}</div></section>')
    page = '<!doctype html><meta charset="utf-8"><title>MV79 spatial review</title><style>body{background:#17292b;color:#e1e6e5;font:16px sans-serif;margin:24px}section{border-top:1px solid #53666a}section>div{display:flex;flex-wrap:wrap}figure{margin:8px;flex:1;min-width:360px}img{width:100%;max-width:960px}a{color:#b5dace}</style>'
    page += '<h1>MV79 / 960 x 720 / ' + html.escape(meta["renderer"]) + '</h1><p>Native screenshots. Click an image for its original PNG. q0 north / q1 east / q2 south / q3 west. Steady frames after the first witness; not full-shell or transition-video acceptance.</p>'
    (folder / "gallery.html").write_text(page + "".join(rows), encoding="utf8")
    summary = {"evidence": str(folder), "frames": len(frames), "checks": meta["checks"],
               "identical_no_gate_pairs": unchanged_controls, "hashes_verified": True,
               "complete_expected_matrix": True, "human_qa": report["human_qa"]}
    (folder / "analysis.json").write_text(json.dumps(summary, indent=2), encoding="utf8")
    print(json.dumps(summary))
