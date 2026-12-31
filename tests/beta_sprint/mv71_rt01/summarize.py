"""Verify a matched forward/reverse pair. Emit a compact summary without local profile data."""
import hashlib
import json
from pathlib import Path
from statistics import median
import sys

LEVELS = ("S01", "S03", "S05")
PARTS = ("to_host", "audio", "chapter", "visual_others", "accents", "unwind")
HERE = Path(__file__).resolve().parent


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_pair(paths):
    runs, samples = [], {level: [] for level in LEVELS}
    for name, path in zip(("forward", "reverse"), paths, strict=True):
        def read(file):
            return json.loads((path / file).read_text(encoding="utf8"))

        receipt, report = read("receipt.json"), read("report.json")
        bench = read("bench.json")
        n = receipt["repeats"]
        ids = LEVELS if name == "forward" else LEVELS[::-1]
        if (receipt["order"] != name or n < 2 or not receipt["private_desktop"] or receipt["external_input"]
                or receipt["report"] != sha(path / "report.json") or receipt["sources"] != sha(path / "sources.json")
                or receipt["script"] != sha(HERE / "shift.gd") or receipt["runner"] != sha(HERE / "run.py")
                or read("import.json") != {"exit": 0, "issues": []}
                or bench != {"exit": 0, "issues": [], "checks": receipt["checks"]}
                or report["checks"] != receipt["checks"] or report["checks"] < 1 or report["failures"]
                or report["display"] != "headless"
                or [(r["id"], r["trial"]) for r in report["rows"]] != [(i, j) for i in ids for j in range(n)]):
            raise ValueError(f"Invalid measurement receipt in {path}")
        for row in report["rows"]:
            t, m = row["us"], row["native"]
            win = row["id"] == "S03"
            if (row["goal"] != win or row["edge_hint"] != (row["id"] == "S05") or m["delta"] != 1
                    or t["finish"] != m["finished"] - m["step"] or t["finish"] != sum(t[k] for k in PARTS)
                    or t["last_interval"] < t["finish"] + t.get("goal_total", 0)
                    or (win and t["goal_total"] != t["shell_win"] + t["result_ui"])):
                raise ValueError(f"Broken timing boundary in {path} {row['id']}")
            samples[row["id"]].append(row)
        runs.append(dict(directory=path.name, **receipt, exit=bench["exit"], issues=bench["issues"]))
    for key in ("head", "engine", "runner", "script", "sources", "fixed_fps", "audio", "repeats"):
        if runs[0][key] != runs[1][key]:
            raise ValueError("Unmatched " + key)
    return runs, samples


def summarize(rows):
    first = rows[0]
    level = {k: first[k] for k in ("map", "level_hash", "cubes", "faces", "walkable", "edge_hint", "goal")}
    for row in rows:
        if (any(row[k] != v for k, v in level.items()) or row["keys"] != first["keys"]
                or row["listeners"] != first["listeners"] or row["us"].keys() != first["us"].keys()):
            raise ValueError("Mismatched inputs or timings " + first["id"])
    times = [row["us"] for row in rows]
    for t in times:
        # Repeated independent queries, not exclusive child timings in the live callback.
        t["estimated_kernel_safety"] = 2*t["safety_before"] + t["safety_after"] + t["safety_motion"]
        t["lights_paired_difference"] = t["all_lights"] - t["shared_snapshot_all_lights"]

    def ms(value):
        return round(value / 1000, 4)

    level["samples"] = len(times)
    level["statekey_sha256"] = {k: hashlib.sha256(v.encode()).hexdigest() for k, v in first["keys"].items()}
    level["median_ms"] = {k: ms(median(t[k] for t in times)) for k in sorted(times[0])}
    level["range_ms"] = {k: [ms(fn(t[k] for t in times)) for fn in (min, max)]
                         for k in ("request", "finish", "last_interval", "other_frame_max",
                                   "bare_finish", "refresh_guidance", "lights_paired_difference")}
    level["ms_in_run_order"] = {k: [ms(t[k]) for t in times]
                                for k in ("finish", "last_interval", "goal_total", "shell_win", "result_ui")
                                if k in times[0]}
    level["after_reset_finish_median_ms"] = ms(median(r["us"]["finish"] for r in rows if r["trial"]))
    return level


if __name__ == "__main__":
    receipts, grouped = read_pair(map(Path, sys.argv[1:]))
    results = dict(runs=receipts, levels={k: summarize(v) for k, v in grouped.items()})
    print(json.dumps(results, indent=2))
