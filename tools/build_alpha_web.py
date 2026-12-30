"""Freeze and export an isolated, local-only Godot rescue playtest."""

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from uuid import uuid4
from zipfile import ZIP_DEFLATED, ZipFile

from stage_alpha_media import verified_source


ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "AlphaGame"
TOOLS = ROOT.parent / "GodotTools"
VERSION = "4.5.1-stable"
ENGINE_VERSION = "4.5.1.stable.official.f62fdbde1"
REVIEWED_EXTRA = "godot-cpp/__pycache__/binding_generator.cpython-313.pyc"
RUNTIME_DIRS = ("app", "audio", "data", "input", "save", "simulation", "ui", "world")
ENGINE_ERROR = re.compile(r"(?m)^\s*(?:SCRIPT ERROR|ERROR):")
WEB_FILES = {
    "index.html", "index.js", "index.wasm", "index.pck", "index.png",
    "index.icon.png", "index.apple-touch-icon.png", "index.audio.worklet.js",
    "index.audio.position.worklet.js",
}


def fail_if_redirected(path):
    if path.is_symlink() or path.is_junction():
        raise ValueError(f"Unexpected redirected path: {path}")


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def identity(path):
    if not path.is_file():
        raise ValueError(f"Missing file: {path}")
    fail_if_redirected(path)
    return {"bytes": path.stat().st_size, "sha256": digest(path)}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def verify_engine():
    design = ROOT / "docs" / "alpha"
    plan_path = design / "export.json"
    plan_sha = digest(plan_path)
    if plan_sha != read_json(design / "manifest.json")["sha256"]["export.json"]:
        raise ValueError("The frozen Web export plan changed.")
    plan = read_json(plan_path)
    pinned = dict(plan["offline_check"]["relative_to_tools_sha256"])
    pinned[f"downloads/{VERSION}/godot.zip"] = plan["engine"]["editor"]["sha256"]
    pinned[f"downloads/{VERSION}/templates.tpz"] = plan["engine"]["templates"]["sha256"]
    for path, sha in pinned.items():
        if identity(TOOLS / path)["sha256"] != sha:
            raise ValueError(f"Pinned Godot bytes changed: {path}")

    installed = TOOLS / "versions" / VERSION
    expected = read_json(installed / "install.json")
    if expected["editorVersion"] != ENGINE_VERSION:
        raise ValueError("The installed Godot version does not match the playtest pin.")
    declared = expected["files"]
    actual = set()
    for path in installed.rglob("*"):
        fail_if_redirected(path)
        if path.is_file():
            actual.add(path.relative_to(installed).as_posix())
    actual.remove("install.json")
    extras = actual - declared.keys()
    if declared.keys() - actual or extras - {REVIEWED_EXTRA}:
        raise ValueError("The shared Godot installation has new inventory drift.")
    for prop, entry in declared.items():
        if identity(installed / prop) != {"bytes": entry["bytes"], "sha256": entry["sha256"]}:
            raise ValueError(f"Shared Godot file changed: {prop}")
    return {"version": ENGINE_VERSION, "export_plan_sha256": plan_sha, "pinned_sha256": pinned,
            "declared_matches": len(declared), "unused_native_extras": sorted(extras)}


def freeze_source(target, *, portrait=False):
    media = verified_source()
    parcel = PROJECT / "assets" / "parcel"
    fail_if_redirected(parcel)
    paths = [PROJECT / "project.godot", PROJECT / "export_presets.cfg"]
    if portrait:
        paths.append(PROJECT / "host" / "playables_shell.html")
    for name in RUNTIME_DIRS:
        root = PROJECT / name
        fail_if_redirected(root)
        for path in root.rglob("*"):
            fail_if_redirected(path)
            if path.is_file() and path.suffix in {".gd", ".gdshader", ".uid", ".tscn", ".tres"}:
                paths.append(path)
    for name, expected in sorted(media.items()):
        source = parcel / name
        if not source.resolve().is_relative_to(parcel.resolve()):
            raise ValueError(f"Asset leaves parcel directory: {name}")
        if source.read_bytes() != expected:
            raise ValueError(f"Staged media does not match the creative manifest: {name}")
        paths.append(source)

    receipt = {}
    for source in sorted(paths):
        relative = source.relative_to(PROJECT)
        output = target / relative
        data = identity(source)
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, output)
        if identity(output) != data:
            raise ValueError(f"Source changed while freezing: {relative}")
        receipt[relative.as_posix()] = data
    return receipt


def godot(run, flags, log_name):
    command = [sys.executable, "-B", str(TOOLS / "godot.py"), "launch", "--version",
               VERSION, "--state-dir", str(run / "tool-state"), str(run / "source"),
               "--", *flags]
    log = run / log_name
    with log.open("wb") as stream:
        result = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                timeout=240, check=False)
    body = log.read_text(encoding="utf-8", errors="replace")
    if result.returncode or ENGINE_ERROR.search(body):
        raise RuntimeError(f"Godot failed (exit {result.returncode}): {log}")
    return body


def package(run):
    web = run / "web"
    files = set()
    for entry in web.iterdir():
        if not entry.is_file() or entry.name not in WEB_FILES:
            raise ValueError(f"Unexpected Web export entry: {entry.name}")
        fail_if_redirected(entry)
        files.add(entry.name)
    if WEB_FILES - files:
        raise ValueError(f"Missing Web export files: {sorted(WEB_FILES - files)}")
    notices = TOOLS / "versions" / VERSION / "notices"
    for name in ("LICENSE.txt", "COPYRIGHT.txt"):
        output = f"GODOT-{name}"
        shutil.copyfile(notices / name, web / output)
        files.add(output)

    exported = {name: identity(web / name) for name in sorted(files)}
    if any(entry["bytes"] == 0 for entry in exported.values()):
        raise ValueError("The Web export contains an empty file.")
    archive_path = run / "web.zip"
    extracted = run / "verify"
    with ZipFile(archive_path, "x", ZIP_DEFLATED, compresslevel=6) as archive:
        for name in exported:
            archive.write(web / name, name)
    with ZipFile(archive_path) as archive:
        if archive.testzip() is not None or archive.namelist() != list(exported):
            raise ValueError("ZIP does not contain exactly the expected flat export.")
        extracted.mkdir()
        for name in exported:
            (extracted / name).write_bytes(archive.read(name))
    if {path.name: identity(path) for path in extracted.iterdir()} != exported:
        raise ValueError("Extracted bytes do not match the Web export.")
    return exported, identity(archive_path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--label", choices=("campaign-landscape", "campaign-portrait", "campaign-youtube"),
                        required=True)
    args = parser.parse_args()
    portrait = args.label != "campaign-landscape"
    preset, edition = {
        "campaign-landscape": ("Web", "landscape-crt"),
        "campaign-portrait": ("Playables Portrait", "portrait-preview"),
        "campaign-youtube": ("YouTube Playables Portrait", "portrait-playables"),
    }[args.label]
    verify = verify_engine()
    fail_if_redirected(PROJECT)
    base = ROOT / "AlphaBuilds"
    fail_if_redirected(base)
    run = base / f"{args.label}-{uuid4().hex[:12]}"
    run.mkdir(parents=True)
    print(f"Local-only playtest: {run}", flush=True)
    source = freeze_source(run / "source", portrait=portrait)
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    (run / "web").mkdir()
    actual_version = godot(run, ["--version"], "version.log").strip()
    if actual_version != ENGINE_VERSION:
        raise ValueError(f"Unexpected engine version: {actual_version}")
    godot(run, ["--headless", "--editor", "--import"], "import.log")
    godot(run, ["--headless", "--export-release", preset,
                str(run / "web" / "index.html")], "export.log")
    files, archive = package(run)
    receipt = {"label": args.label, "utc": datetime.now(timezone.utc).isoformat(),
               "edition": edition,
               "preset": preset, "rooms": 30,
               "scope": "Local campaign candidate. Not a release, certification or redistribution grant.",
               "checkout_revision": revision, "exact_build_inputs": source,
               "engine": verify, "web": files, "zip": archive}
    (run / "build.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(f"Verified package: {run / 'web.zip'} ({archive['sha256']})")
    print(f"Serve only: {run / 'verify'}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        sys.exit(f"Alpha Web build stopped: {error}")
