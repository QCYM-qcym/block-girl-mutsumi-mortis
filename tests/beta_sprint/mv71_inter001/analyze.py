"""Check the drawn pause control against the current gameplay world."""
import json
from pathlib import Path
import sys


def check(folder):
    data = json.loads((folder / "report.json").read_bytes())
    process = json.loads((folder / "process.json").read_bytes())
    if process["code"] or process["issues"] or data["failures"] or len(data["rows"]) != 184:
        raise ValueError(f"Incomplete or failed probe in {folder}")
    errors = 0
    for level in ("L01", "S01"):
        for source in (0, 1):
            case = f"{level}_{source}"
            rows = [r for r in data["rows"] if r["case"] == case]
            if len(rows) != 46 or rows[0]["world"] != source or rows[-1]["world"] != 1 - source:
                raise ValueError(f"Missing transition in {case}")
            changes = []
            bad = []
            for tick, row in enumerate(rows):
                if row["tick"] != tick or row["draw"] != rows[0]["draw"] + tick:
                    raise ValueError(f"Nonconsecutive sample {case} {tick}")
                world = row["world"]
                if tick and world != rows[tick - 1]["world"]:
                    changes.append(tick)
                # Idle button face, B-G separation on the tested Forward+ palette.
                _, green, blue = bytes.fromhex(row["pixel"])
                tests = {
                    "hud": row["hud"] == world,
                    "label": row["text"].startswith(("表世界", "里世界")[world]),
                    "view": row["view"] == world,
                    "accent": row["accent"] == ("9ce1d7", "c4b7ed")[world],
                    "face": (blue - green >= 17) == bool(world),
                }
                if not all(tests.values()):
                    bad.append((tick, [key for key, ok in tests.items() if not ok]))
            print(folder.name, case, "commit", changes, "mismatch", bad)
            errors += len(bad) + int(len(changes) != 1)
    return errors


if __name__ == "__main__":
    sys.exit(int(sum(check(Path(sys.argv[1]) / mode) for mode in ("standard", "reduced")) > 0))
