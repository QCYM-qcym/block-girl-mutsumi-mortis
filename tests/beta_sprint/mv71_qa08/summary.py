"""Print wall times in ms. CPU microbenchmarks are independent, not additive."""
import json
from pathlib import Path
import sys


def report(folder):
    data = json.loads((folder / "report.json").read_text("utf8"))
    assert not data["failures"] and len(data["rows"]) == 6
    for row in data["rows"]:
        label = f"{folder.name} S0{row['level']}/{row['cycle']}"
        if folder.name == "kernel":
            fields = ("request", "finish", "complete", "idle", "lights", "shared_snapshot")
            print(label, *(round(row[k]/1000, 2) for k in fields), row["faces"])
        else:
            start = row["draw_end"] - row["last"]
            assert start <= row["commit_tail"] <= row["native_end"] <= row["pre_draw"] <= row["draw_end"]
            fields = (row["request"], row["last"], row["commit_tail"]-start,
                      row["pre_draw"]-row["commit_tail"], row["draw_end"]-row["pre_draw"],
                      row["duplicate_us"], row.get("capture_before", 0), row.get("capture_after", 0))
            print(label, *(round(v/1000, 2) for v in fields), row["reused"], row["resource_delta"])


if __name__ == "__main__":
    root = Path(sys.argv[1])
    print("kernel: request finish complete idle lights shared faces")
    report(root / "kernel")
    print("render: request last to_commit after_commit draw duplicate capture_before capture_after reused resource_delta")
    for stage in ("gl", "capture", "forward"):
        report(root / stage)
