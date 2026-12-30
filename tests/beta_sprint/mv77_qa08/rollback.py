"""Separate UX check. The MV75 contract explicitly expects a hidden preview badge after rollback."""
import json
from pathlib import Path
import sys


def review(folder):
    data = json.loads((folder / "report.json").read_text("utf8"))
    if data["failures"]:
        raise ValueError("Resolve functional failures first")
    observed = data["observed"]
    if observed["cold_retry"]["bus"] or observed["cold_retry"]["error"]:
        raise ValueError("Unmute retry failed")
    hits = []
    for name in ("menu_failed", "menu_again", "cold_failed", "cold_third"):
        row = observed[name]
        if not (row["saved"]["muted"] and row["bus"] and not row["mute"] and row["error"]):
            raise ValueError("Missing muted rollback scenario: " + name)
        if not row["badge"] and row["error"] == "无法写入临时存档，原存档未修改。":
            hits.append(name)
    print(folder.name, "unmarked muted rollback", hits)
    return hits


if __name__ == "__main__":
    results = [review(Path(sys.argv[1]) / stage) for stage in ("900_cold", "960_cold")]
    sys.exit(int(any(results)))
