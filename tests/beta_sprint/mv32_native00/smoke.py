"""Run a trusted MV31 export on a private Windows desktop. No input or screenshots."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "mv30_space009"))
from run_isolated import isolated


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main(export, output, expected_commit):
    origin = json.loads((export / "origin.json").read_text(encoding="utf8"))
    files = json.loads((export / "files.json").read_text(encoding="utf8"))
    if origin["commit"] != expected_commit or files["Mutsumi.exe"] != origin["template_sha256"]:
        raise ValueError("Unexpected export identity")
    output.mkdir(parents=True, exist_ok=False)
    game = output / "本地试玩 Win64"
    game.mkdir()
    for name in ("Mutsumi.exe", "Mutsumi.pck"):
        shutil.copyfile(export / "trial" / name, game / name)
        if digest(game / name) != files[name]:
            raise ValueError("Unexpected digest for " + name)
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
        folder = output / key
        folder.mkdir()
        os.environ[key] = str(folder)
    args = [str(game / "Mutsumi.exe"), "--verbose", "--audio-driver", "Dummy",
            "--windowed", "--resolution", "1280x720", "--quit-after", "150"]
    code = isolated(args, game, 90)
    log = output / "APPDATA" / ("MV31Trial_" + expected_commit[:12]) / "logs/godot.log"
    lines = log.read_text(encoding="utf8", errors="replace").splitlines()
    graphics = [line for line in lines if "Using Device" in line]
    issues = [line for line in lines if "ERROR:" in line or "WARNING:" in line]
    # Verbose D3D12 reports this supported fallback for opaque source PNGs.
    fallback = "WARNING: Image format RGB8 not supported by hardware, converting to RGBA8."
    blocking = [line for line in issues if line != fallback]
    shell = any("game/shell/game_feel_shell.tscn" in line for line in lines)
    result = dict(commit=expected_commit, exit_code=code, args=args, graphics=graphics,
                  shell_loaded=shell, issues=issues, blocking=blocking,
                  rgb8_conversions=issues.count(fallback), human_qa="NOT_RUN", desktop="private",
                  exe=files["Mutsumi.exe"], pck=files["Mutsumi.pck"])
    (output / "smoke.json").write_text(json.dumps(result, indent=2), encoding="utf8")
    print(json.dumps(result))
    if code or not graphics or not shell or blocking:
        raise SystemExit(1)


if __name__ == "__main__":
    source, destination, commit = sys.argv[1:]
    main(Path(source).resolve(), Path(destination).resolve(), commit)
