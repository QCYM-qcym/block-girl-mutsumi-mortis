"""Offline negative controls using a completed campaign, without editing any evidence."""
import copy
import sys
from pathlib import Path
from campaign import INDICES, read_report, validate_images, failures, chain_failures


def audit(out):
    previous = None
    for stage in INDICES:
        folder = out / stage
        record = read_report(folder / "process.json")
        report = record["report"]
        assert record["status"] == "PASS" and not record["issues"]
        assert not validate_images(folder, report, stage)
        for key, value in (("sha256", "0" * 64), ("id", "wrong"), ("draw", 0)):
            bad = copy.deepcopy(report)
            bad["frames"][1][key] = value
            assert validate_images(folder, bad, stage), key
        bad = copy.deepcopy(record)
        bad["report"]["snapshots"][-1]["completed"].append("unearned")
        assert "incomplete or inconsistent progression snapshot" in failures(bad, stage)
        if previous:
            assert not chain_failures(previous, record)
            bad = copy.deepcopy(record)
            bad["report"]["boot_save_sha256"] = "0" * 64
            assert "cold primary/progress handoff mismatch" in chain_failures(previous, bad)
        previous = record
        print(stage, "offline controls passed")


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("assertions required")
    audit(Path(sys.argv[1]))
