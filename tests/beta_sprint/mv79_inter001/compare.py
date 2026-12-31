"""Compare every drawn orthographic pose and cross-check with Godot vertex samples."""
import json
from pathlib import Path
import sys

import numpy as np
from scipy.spatial import ConvexHull


def measure(folder):
    folder = Path(folder) / "menu"
    report = json.loads((folder/"report.json").read_bytes())
    assert not report["failures"] and len(report["frames"]) == 168
    hulls = []
    for layer in range(2):
        points = np.fromfile(folder/f"mesh{layer}.bin", dtype="<f4").reshape(-1,3)
        hulls.append(points[ConvexHull(points).vertices])
    rows = {}
    for width, layer, screen, origin, a, b, c, size, panel in report["poses"]:
        # Camera pitch does not affect horizontal projection. At fixed height 900
        # the orthographic scale is 900 / camera.size pixels per model unit.
        x = origin + (900/size) * (hulls[layer] @ [a,b,c])
        assert abs(panel - max(330, 0.3*width)) < 0.001
        rows.setdefault(width, []).append([x.min()-panel, width-x.max(), size, layer])
    print(folder, len(report["poses"]), report["checks"])
    result = {}
    for width, data in rows.items():
        samples = [s for s in report["samples"] if s["name"].startswith(str(width)+"_")]
        assert len(samples)==14 and min(min(s["top"],s["bottom"]) for s in samples)>0
        values = np.array(data)
        assert np.ptp(values[:,2])==0
        for s in samples:
            model = values[values[:,3]==int(s["name"].split("_")[1])]
            error = abs(model[:,:2]-[s["gap"],s["right"]]).max(axis=1).min()
            assert error<0.005,(s["name"],error)
        result[width] = values.min(axis=0)[:3]
    return result


if __name__ == "__main__":
    results = [measure(path) for path in sys.argv[1:]]
    for width in results[-1]:
        print(width,*[np.round(r[width],3) for r in results])
    assert len(results[-1])==12 and all(min(row[:2])>=8 for row in results[-1].values())
