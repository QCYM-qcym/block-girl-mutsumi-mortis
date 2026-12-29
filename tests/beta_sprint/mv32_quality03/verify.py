"""Cross-check the three saved receipts against Owner 12 export metadata."""
import json
from pathlib import Path
import sys
from packed import INDICES, PIN, TESTS, mv, sha
from audit import audit


def verify(out, export):
    identity = mv.read_report(out / "identity.json")
    digest = mv.read_report(export / "files.json")["Mutsumi.pck"]
    entries = json.loads((export / "entries.json").read_text(encoding="utf8"))
    origin = mv.read_report(export / "origin.json")
    if not (digest == identity["pck_sha256"] == sha(out / "mount/game.pck")):
        raise ValueError("wrong export")
    required = ("game/shell/game_feel_shell", "foundation/rules/goal_evaluator",
                "experiments/spatial_puzzle_batch_01/maps/map_factory")
    if any(p.endswith(".gd") for p in entries) or any(
            base + suffix not in entries for base in required for suffix in (".gdc", ".gd.remap")):
        raise ValueError("unexpected source or missing compiled dependency")
    files = mv.hashes(out / "mount")
    if set(files) != {"game.pck", *(Path(t).name for t in TESTS)} or files != identity["sources"]:
        raise ValueError("unexpected mount contents")
    audit(out)
    rows = []
    for stage in INDICES:
        rec = mv.read_report(out / stage / "process.json")
        args = rec["arguments"]
        if (any(rec[k] != v for k, v in identity.items()) or rec["engine_sha256"] != PIN
                or Path(args[0]) != mv.ENGINE or Path(args[args.index("--main-pack")+1]) != out / "mount/game.pck"
                or rec["exit_code"] or rec["log_errors"] or rec["source_drift"]):
            raise ValueError(stage)
        r = rec["report"]
        rows.append(dict(stage=stage, pid=r["pid"], checks=r["checks"], goals=len(r["goal_records"]),
                         images=len(r["frames"]), recent=r["progress"]["recent"],
                         completed=len(r["progress"]["completed"]), unlocked=len(r["progress"]["unlocked"]),
                         primary=r["final_save_sha256"], receipt=sha(out / stage / "process.json")))
    print(json.dumps(dict(export_commit=origin["commit"], pck=digest, entries_sha256=sha(export / "entries.json"),
                          bytecode_entries=sum(p.endswith(".gdc") for p in entries), stages=rows), indent=2))


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("assertions required")
    verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
