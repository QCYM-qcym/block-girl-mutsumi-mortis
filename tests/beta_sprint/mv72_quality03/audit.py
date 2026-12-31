"""Check an existing paired capture without launching Godot."""
from pathlib import Path
import sys
from run import digest, read, require


def audit(root):
    inputs = [read(root / m / "inputs.json") for m in ("old", "new")]
    require(inputs[0].keys() == inputs[1].keys(), "different input set")
    changed = {Path(k).name for k in inputs[0] if inputs[0][k] != inputs[1][k]}
    require(changed == {"contextual_guide.gd", "spatial_lab.gd", "spatial_level.gd",
                        "mechanism_accents.gd"}, "unexpected A/B sources")
    for m in ("old", "new"):
        manifest = read(root / m / "manifest.json")
        folder = root / m / "run/capture"
        require(manifest["passed"] and digest(folder / "shots.json") == manifest["runs"][m]["shots"],
                "incomplete evidence")
        rows = read(folder / "shots.json")["rows"]
        require(len(rows) == 83, "route coverage")
        previous = None
        shifts = goals = 0
        for row in rows:
            if previous and previous["scope"] == row["scope"]:
                shifts += (previous["state"]["player"]["location"]["layer"]
                           != row["state"]["player"]["location"]["layer"])
            if row["goal"]:
                goals += 1
                require(any(r["kind"] == "GOAL" and r["completed"] for r in row["records"]),
                        row["label"] + " missing completed marker")
            if m == "new":
                changed = not previous or any(row[k] != previous[k] for k in ("scope", "count", "state"))
                require(row["calls"] == int(changed), row["label"] + " unexpected call count")
            previous = row
        require(shifts == 6 and goals == 10, "shift or completion coverage")
        print(m, len(rows), shifts, goals, sum(r["calls"] for r in rows))


if __name__ == "__main__":
    audit(Path(sys.argv[1]))
