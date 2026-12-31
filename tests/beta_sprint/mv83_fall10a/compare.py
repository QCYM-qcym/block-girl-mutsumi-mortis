"""Compare the two private runs, allowing only west-to-north framing changes."""
import json
from pathlib import Path
import sys


def read(path):
    return json.loads((Path(path) / "report.json").read_text(encoding="utf8"))


base, fixed = map(read, sys.argv[1:])
assert not fixed["failures"] and len(fixed["summary"]) == 24
target = set()
for old, new in zip(base["summary"], fixed["summary"], strict=True):
    # Label, quadrants, source size, minimum size, target size, peak step, final transform
    assert old[:4] == new[:4] and old[5] == new[5] and old[7] == new[7], new[0]
    if old[1:3] == [3, 0]:
        target.add(old[0])
        assert new[4] > old[4] and new[6] < old[6], new
        print(new[0], "size", old[4], new[4], "peak", old[6], new[6])
assert len(target) == 8
assert sorted(base["failures"]) == sorted(key + " west-north zoom" for key in target)
for old, new in zip(base["rows"], fixed["rows"], strict=True):
    assert old[:2] == new[:2] and old[6] == new[6], new
    if old[0] not in target:
        assert old == new, new
print("Matched endpoints and rotation bases across", len(fixed["rows"]), "frames")
