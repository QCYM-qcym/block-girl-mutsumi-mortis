"""Check the delivered data against real Shell registrations; never launch Godot."""
import argparse
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
GUIDE = "game/levels/mutsumi/spatial_chapter/guidance/guide_zh.json"
LIMITS = {"objective": 32, "hint": 42, "insight": 42}


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key: {key}")
        result[key] = value
    return result


def run(evidence):
    evidence.mkdir(parents=True, exist_ok=False)
    sources, rows, failures = {}, [], []

    def read(relative):
        raw = (ROOT / relative).read_bytes()
        sources[relative] = hashlib.sha256(raw).hexdigest()
        return raw.decode("utf-8")

    def require(condition, message):
        if not condition:
            failures.append(message)

    try:
        guide = json.loads(read(GUIDE), object_pairs_hook=unique_object)
        catalog = read("game/shell/level_catalog.gd")
        catalog_paths = re.findall(r'const (?:DEFAULT|SPATIAL)_CATALOG := "res://([^"]+)"', catalog)
        require(len(catalog_paths) == 2, "expected the two actual Shell catalogs")
        for path in catalog_paths:
            for entry in json.loads(read(path), object_pairs_hook=unique_object)["levels"]:
                scene = read(entry["scene"].removeprefix("res://"))
                resource_path = entry["resource"].removeprefix("res://")
                resource = read(resource_path)
                registered = re.search(r'^level_id = &?"([^"]+)"', resource, re.M).group(1)
                require(registered == entry["id"], f"metadata mismatch: {entry['id']}")
                match = re.search(r'^map_id = &"([^"]+)"', scene, re.M)
                identity = match.group(1) if match else registered
                if match:
                    author = read(f"experiments/spatial_puzzle_batch_01/maps/authoring/{identity}/level.tscn")
                    require(f'level_id = &"{identity}"' in author, f"saved map mismatch: {identity}")
                else:
                    require(entry["resource"] in scene, f"scene content binding missing: {identity}")
                value = guide.get(identity, {})
                require(isinstance(value, dict) and set(value) == set(LIMITS), f"fields: {identity}")
                lengths = {}
                for field, limit in LIMITS.items():
                    text = value.get(field) if isinstance(value, dict) else None
                    valid = isinstance(text, str) and bool(text.strip())
                    require(valid, f"empty/non-string {identity}.{field}")
                    if valid:
                        lengths[field] = len(text)
                        require(len(text) <= limit, f"length {identity}.{field}: {len(text)} > {limit}")
                        require(not any(ord(c) < 32 for c in text), f"control character: {identity}.{field}")
                hint = value.get("hint", "") if isinstance(value, dict) else ""
                if isinstance(hint, str):
                    require(not re.search(r"EAST|WEST|NORTH|SOUTH|RIGHT3|face_axis|U_POS|U_NEG|V_POS|V_NEG|\[[0-3, ]+\]|\([0-9, ]+\)", hint), f"explicit solution token: {identity}")
                rows.append({"registry_id": entry["id"], "guide_key": identity, "lengths": lengths})
        ids = [row["guide_key"] for row in rows]
        require(len(ids) == len(set(ids)) == 10, "expected ten distinct real identities")
        require(set(guide) == set(ids), "missing or extra guide key")
        require(ids[-1] == "rubik_spatial_puzzle_01", "chapter terminal identity changed")
        # Bind the editorial audit to the actual gameplay/visual sources, not copies.
        for path in [
            "game/shell/game_shell.gd",
            "game/levels/mutsumi/batch_01/content_state.gd",
            "game/levels/mutsumi/batch_01/content_hints.gd",
            "game/levels/mutsumi/batch_02/batch_02_hints.gd",
            "game/levels/mutsumi/spatial_chapter/spatial_level.gd",
            "experiments/spatial_puzzle_batch_01/maps/map_factory.gd",
            "experiments/spatial_puzzle_batch_01/host/spatial_lab.gd",
        ]:
            read(path)
    except (OSError, ValueError, KeyError, AttributeError, TypeError, IndexError) as error:
        failures.append(f"invalid data/source: {error}")
    report = {
        "status": "FAIL" if failures else "PASS",
        "scope": "static identity/contract/length checks; source editorial review in README",
        "limits_unicode_code_points": LIMITS,
        "mappings": rows,
        "terminal_map_id": rows[-1]["guide_key"] if rows else None,
        "sources_raw_sha256": sources,
        "failures": failures,
        "godot_runtime": "NOT_RUN",
        "graphical": "NOT_RUN",
        "human_comprehension": "NOT_RUN",
        "ui_wiring": "PENDING_00",
    }
    (evidence / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "maps": len(rows), "failures": failures, "report": str(evidence / "report.json")}, ensure_ascii=False))
    return bool(failures)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--evidence", required=True, type=Path)
    raise SystemExit(run(parser.parse_args().evidence))
