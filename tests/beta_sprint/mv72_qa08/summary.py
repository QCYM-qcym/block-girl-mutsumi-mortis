"""Compare raw serialized outputs separately from timing. Fail closed on missing evidence."""
import json
from pathlib import Path
from statistics import median
import sys


def read(root, stage):
    folder = root / stage
    process = json.loads((folder / "process.json").read_text("utf8"))
    data = json.loads((folder / "report.json").read_text("utf8"))
    if process["code"] or process["issues"] or data["failures"]:
        raise ValueError(stage)
    return data


def audit(root, group, stages, metric):
    data = {stage: read(root, stage) for stage in stages}
    output = data[stages[0]]["outputs"]
    if not all(row["outputs"] == output for row in data.values()):
        raise ValueError("route output mismatch")
    keys = [entry["key"] for entry in output if "key" in entry]
    if len(keys) != (48 if group == "cpu" else 32):
        raise ValueError("incomplete key trace")
    print(group, len(keys), "state keys", len(output)-len(keys), "negative cases")
    for level in (1, 3, 5):
        for field in ("request", metric):
            samples = [[r[field]/1000 for s in stages if "_"+side in s
                        for r in data[s]["rows"] if r["level"] == level] for side in ("a", "b")]
            a, b = map(median, samples)
            print(f"S0{level} {field}: {a:.2f} -> {b:.2f} ms, {(a-b)/a:.1%} reduction", samples)
    return keys


if __name__ == "__main__":
    base = Path(sys.argv[1])
    cpu = audit(base, "cpu", ["cpu_a", "cpu_b", "cpu_b2", "cpu_a2"], "finish")
    gl = audit(base, "gl", ["gl_a", "gl_b"], "last")
    # 3 CPU cycles and 2 GL cycles per chapter. Compare both shared cycles.
    offset = 0
    selected = []
    for length in (3, 5, 8):
        selected.extend(cpu[offset:offset+2*length])
        offset += 3*length
    if selected != gl:
        raise ValueError("CPU/GL key drift")
    print("Cross-backend StateKeys match")
