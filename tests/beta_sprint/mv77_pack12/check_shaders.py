"""Python 3.14+. Run after mv75 with arguments NATIVE_ROOT SOURCE_SHA.

Compare the trusted mv31 release pack to Git, independently of the staging tree.
"""
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tests/beta_sprint/mv37_author02"))
from audit import records


def check(native, source):
    if not re.fullmatch("[0-9a-f]{40}", source):
        raise ValueError("Expected full source SHA")
    if json.loads((native / "origin.json").read_bytes())["commit"] != source:
        raise ValueError("Wrong source")
    pack = (native / "trial/Mutsumi.pck").read_bytes()
    digest = sha256(pack).hexdigest()
    if digest != json.loads((native / "files.json").read_bytes())["Mutsumi.pck"]:
        raise ValueError("Changed PCK")
    paths = subprocess.check_output(
        ["git", "ls-tree", "-rz", "--name-only", source, "--",
         "game", "production", "foundation", "experiments"], cwd=ROOT
    ).decode().split("\0")
    missing = {p for p in paths if p.endswith(".gdshader")}
    hashes = {}
    for name, data in records(pack):
        if not name.endswith(".gdshader"):
            continue
        if name not in missing:
            raise ValueError("Unexpected or duplicate shader " + name)
        missing.remove(name)
        original = subprocess.check_output(["git", "cat-file", "blob", source + ":" + name], cwd=ROOT)
        if data != original:
            raise ValueError("Shader differs from Git " + name)
        hashes[name] = sha256(data).hexdigest()
    if missing or not hashes:
        raise ValueError(f"Incomplete shader inventory {sorted(missing)}")
    return {"source": source, "pck": digest, "matched": hashes}


if __name__ == "__main__":
    native_path, commit = sys.argv[1:]
    print(json.dumps(check(Path(native_path), commit), indent=2))
