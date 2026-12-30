import os
import shutil
import sys
from pathlib import Path

import run_ab as ab

root = Path(sys.argv[1]).resolve()
ab.require(root.parent==Path("E:/godot/qa") and root.name.startswith("mv66-quality03-"),"output")
project = root/"base/project"
info = ab.read(root/"manifest.json")
ab.require(ab.digest(ab.ENGINE)==ab.PIN and ab.digest(project/ab.SCRIPT)==info["probe"],"inputs")
ab.SCRIPT = "tests/beta_sprint/mv66_quality03/motion.gd"
os.environ["MV66_MODE"] = "visual"
shutil.copyfile(ab.ROOT/ab.SCRIPT,project/ab.SCRIPT)
results = []
for key,src in [("A","original.gd"),("B","candidate.gd")]:
    ab.require(ab.digest(root/src)==info["sources"][key],"source")
    shutil.copyfile(root/src,project/ab.TARGET)
    folder = root/("motion"+key)
    ab.launch(project,folder)
    results.append(ab.read(folder/"capture/shots.json")["rows"])
ab.require(len(results[0])==128 and results[0]==results[1],"motion difference")
print("128 identical frames, camera transforms and guides")
