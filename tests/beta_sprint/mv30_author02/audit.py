"""Read-only delivery/registry/package audit; never launches the original package.

Godot work runs on a new, declared-files-only copy, without editor/import or OS
input. Hashes here identify audit evidence; they do not change authoring rules.
"""
import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess


ROOT = Path(__file__).resolve().parents[3]
BASE = "d2dcf255601622e56879d48a1db09d824a831f1b"
SCOPES = ["game/levels/mutsumi/spatial_chapter",
          "experiments/spatial_puzzle_batch_01/maps", "game/shell/level_catalog.gd"]


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], timeout=30)


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def checked_path(base, relative):
    rel = PurePosixPath(relative)
    if rel.is_absolute() or ".." in rel.parts or "\\" in relative or ":" in relative:
        raise ValueError("Unsafe manifest path: " + relative)
    path = (base / relative).resolve()
    if not path.is_relative_to(base.resolve()):
        raise ValueError("Manifest path escaped: " + relative)
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", required=True, type=Path)
    parser.add_argument("--evidence", required=True, type=Path)
    parser.add_argument("--godot", required=True, type=Path)
    args = parser.parse_args()
    build, evidence = args.build.resolve(), args.evidence.resolve()
    if evidence == build or evidence.is_relative_to(build) or evidence.is_relative_to(ROOT):
        parser.error("Evidence must be outside the original Build and source tree")
    evidence.mkdir(parents=True, exist_ok=False)
    checks, failures, warnings = [], [], []

    def check(condition, label):
        checks.append(label)
        if not condition:
            failures.append(label)

    head = git("rev-parse", "HEAD").decode().strip()
    git("merge-base", "--is-ancestor", BASE, head)
    receipt = read_json(ROOT / "docs/beta-sprint/ui-motion-native-01/BUILD_RECEIPT.json")
    identity_path = build / "BUILD_IDENTITY.json"
    identity = read_json(identity_path)
    check(identity["integration_commit"] == receipt["source_commit"], "Build source matches receipt")
    check(digest(identity_path) == receipt["build_identity_sha256"], "Build identity SHA matches receipt")
    check(digest(build.with_suffix(".zip")) == receipt["archive_sha256"], "Immutable ZIP SHA matches receipt")
    check(identity["main_scene"] == "res://game/shell/game_feel_shell.tscn", "Formal Shell entry")
    paths = [row["path"] for row in identity["files"]]
    check(len(paths) == len(set(paths)), "Manifest paths unique")
    sources = {}
    for row in identity["files"]:
        path = checked_path(build, row["path"])
        check(path.is_file(), "Declared file exists: " + row["path"])
        if not path.is_file():
            continue
        check(path.stat().st_size == row["bytes"] and digest(path) == row["sha256"],
              "Declared bytes/SHA match: " + row["path"])
        if row["kind"] == "git_source":
            check(row["path"].startswith("project/"), "Source belongs to project: " + row["path"])
            sources[row["path"].removeprefix("project/")] = row["sha256"]
    scoped = git("ls-tree", "-r", "--name-only", head, "--", *SCOPES).decode().splitlines()
    source_hashes = {}
    for relative in scoped:
        source_hashes[relative] = digest(ROOT / relative)
        check(relative in sources, "S01-S05 source included: " + relative)
        check(sources.get(relative) == source_hashes[relative], "S01-S05 source SHA: " + relative)
    # Paths are checked against the real manifest, including preload dependencies.
    resource_refs = {}
    for relative in scoped:
        if Path(relative).suffix not in {".gd", ".tscn", ".tres"}:
            continue
        text = (ROOT / relative).read_text(encoding="utf-8-sig")
        refs = re.findall(r'(?:path=|preload\()["\']res://([^"\']+)["\']', text)
        resource_refs[relative] = refs
        for ref in refs:
            check(ref in sources, "Formal resource/preload dependency included: " + ref)
            check((ROOT / ref).is_file() and sources.get(ref) == digest(ROOT / ref),
                  "Formal resource/preload dependency SHA: " + ref)
    contamination = [path for path in sources if any(
        part in {"evidence", "receipts", "profile", "qa-profile", "__pycache__", ".git", ".godot"}
        for part in PurePosixPath(path).parts) or path.endswith((".log", ".zip", ".tmp"))]
    check(not contamination, "No forbidden evidence/profile/cache files classified as Git source")
    candidates = [row for row in identity["files"] if re.search(
        r"floating_cube|option_a2|a2_west", row["path"], re.IGNORECASE)]
    check(all(row["path"].startswith("project/docs/") for row in candidates),
          "Candidate-named files confined to documentation")
    candidate_refs = []
    for relative in sources:
        if relative.startswith(("game/", "foundation/", "experiments/", "prototype/")) and Path(relative).suffix in {".gd", ".tscn", ".tres"}:
            text = (build / "project" / relative).read_text(encoding="utf-8-sig")
            if re.search(r'res://[^"\'\s]*(?:floating_cube|option_a2|a2_west)', text, re.IGNORECASE):
                candidate_refs.append(relative)
    check(not candidate_refs, "No literal active-source resource reference to candidate docs")
    if candidates:
        warnings.append({"id": "MV30-AUTH02-P2-001", "severity": "P2", "category": "DOCUMENTATION_PACKAGE_BLOAT",
                         "message": "Broad formal docs root packages pending A1/A2 reference material; not formal Art activation.",
                         "files": [row["path"] for row in candidates],
                         "bytes": sum(row["bytes"] for row in candidates)})
    doc_delta = git("diff", "--name-only", identity["integration_commit"], head).decode().splitlines()
    check(all(path.startswith(("docs/", "tests/beta_sprint/mv30_author02/")) for path in doc_delta),
          "Build/source delta is documentation or this Owner's audit only")
    version = subprocess.run([str(args.godot), "--version"], capture_output=True, timeout=30,
                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    check(version.returncode == 0 and version.stdout.startswith(b"4.7.2."), "Explicit Godot 4.7.2")
    engine_hash = digest(args.godot)
    catalog = None
    if not failures:
        project = evidence / "project"
        for row in identity["files"]:
            if not row["path"].startswith("project/"):
                continue
            target = checked_path(evidence, row["path"])
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(build / row["path"], target)
        # No old profile, screenshots, logs or undeclared input enters this copy.
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
            folder = evidence / "isolated-profile" / key
            folder.mkdir(parents=True, exist_ok=True)
            env[key] = str(folder)
        command = [str(args.godot), "--headless", "--audio-driver", "Dummy", "--path", str(project),
                   "--script", "res://tests/beta_sprint/spatial_formal/shell_catalog.gd"]
        result = subprocess.run(command, cwd=project, env=env, capture_output=True, timeout=120,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        (evidence / "catalog.stdout.log").write_bytes(result.stdout)
        (evidence / "catalog.stderr.log").write_bytes(result.stderr)
        reports = [json.loads(line) for line in result.stdout.decode("utf-8", errors="replace").splitlines()
                   if line.startswith('{"checks"') or ('"scope":"SPATIAL_FORMAL_CATALOG"' in line)]
        catalog = {"command": command, "exit_code": result.returncode, "reports": reports,
                   "stderr_bytes": len(result.stderr), "profile": str(evidence / "isolated-profile")}
        check(result.returncode == 0 and not result.stderr, "Actual isolated Godot catalog exit0 / stderr empty")
        check(len(reports) == 1 and reports[0].get("checks", 0) > 0 and not reports[0].get("failures"),
              "Existing formal catalog assertions pass")
    # Recheck sources and original declared Build bytes after the isolated child.
    changed_source = [p for p, h in source_hashes.items() if digest(ROOT / p) != h]
    changed_build = [row["path"] for row in identity["files"]
                     if not (build / row["path"]).is_file() or digest(build / row["path"]) != row["sha256"]]
    check(not changed_source and not changed_build, "Original S01-S05 source and declared package bytes untouched")
    report = {"task": "MV30_AUTHOR02", "base": BASE, "head": head, "build": str(build),
              "build_source": identity["integration_commit"], "created_utc": datetime.now(timezone.utc).isoformat(),
              "status": "FAIL" if failures else "PASS_WITH_P2" if warnings else "PASS",
              "checks": len(checks), "failures": failures, "warnings": warnings,
              "declared_files": len(identity["files"]), "kinds": dict(Counter(r["kind"] for r in identity["files"])),
              "scoped_files": source_hashes, "resource_refs": resource_refs, "source_delta": doc_delta,
              "catalog": catalog, "engine_sha256": engine_hash, "engine_version": version.stdout.decode().strip(),
              "changed_sources": changed_source, "changed_build": changed_build,
              "human_qa": "NOT_RUN", "input": "HEADLESS_NO_OS_INPUT", "all_checks": checks}
    (evidence / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: report[key] for key in ("status", "checks", "failures", "declared_files", "catalog")}, ensure_ascii=False))
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
