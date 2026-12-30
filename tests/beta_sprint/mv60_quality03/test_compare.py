"""Synthetic controls for the offline comparator only. Never alters captures."""
import copy
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from PIL import Image

import run


class Comparison(unittest.TestCase):
    scratch = None
    def test_distinguishes_visual_and_state_changes(self):
        with tempfile.TemporaryDirectory(dir=self.scratch) as folder:
            root = Path(folder)
            size = "960x720"
            (root / size).mkdir()
            old = [{"tag":name,"id":"L01","state":"spawn","screen":"playing","world":0}
                   for name in ["unchanged","visual","state"]]
            new = copy.deepcopy(old)
            new[2]["world"] = 1

            def sample(parent, resolution, tag):
                image = Image.new("RGB", (16,16))
                if parent == root and tag == "visual":
                    image.putpixel((3,5), (1,0,0))
                return image

            with patch.object(run,"read",return_value={"passed":True}), \
                 patch.object(run,"verify",return_value=old), \
                 patch.object(run,"image_at",side_effect=sample):
                result = run.compare(root, root/"prior", size, new)
            self.assertEqual([r["same_state"] for r in result], [True,True,False])
            self.assertEqual([r["changed_pixels"] for r in result], [0,1,0])
            self.assertEqual(result[1]["bbox"], (3,5,4,6))
            self.assertEqual(sorted(p.stem for p in (root/size/"changes").glob("*.png")), ["state","visual"])


if __name__ == "__main__":
    import sys
    Comparison.scratch = Path(sys.argv.pop()).resolve()
    if Comparison.scratch.parent != Path("E:/godot/qa") or not Comparison.scratch.name.startswith("mv60-quality03-"):
        raise ValueError("new QA folder required")
    Comparison.scratch.mkdir()
    unittest.main()
