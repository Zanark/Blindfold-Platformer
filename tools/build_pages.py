"""Build the standalone GitHub Pages game from an explicit runtime inventory."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from uuid import uuid4
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT.parent / "GodotTools"
GODOT = "4.5.1-stable"
VERSION = "4.5.1.stable.official.f62fdbde1"
PRESET = "GitHub Pages"
RUNTIME = (
    "project.godot", "app/Main.tscn", "app/PlaySession.gd", "app/Brothers.gd",
    "art/People.gd", "art/Title.svg", "art/visor.svg", "cinema/Bedroom.gd",
    "audio/BrothersAudio.gd", "audio/ComedyScore.gd", "audio/Songbook.gd",
    "campaign/Campaign.gd", "campaign/Dance.gd", "campaign/Difficulty.gd", "campaign/Director.gd",
    "campaign/Mix.gd", "campaign/PairedDeck.gd", "campaign/PowerDeck.gd",
    "campaign/Practice.gd", "campaign/RescueProgress.gd", "campaign/PlayablesProgress.gd",
    "campaign/RoomRhythm.gd", "campaign/Route.gd",
    "simulation/Attempt.gd", "simulation/DeckPath.gd", "simulation/Duet.gd", "simulation/Flight.gd",
    "simulation/Rehearsal.gd", "simulation/TowerRig.gd",
    "ui/Doorway.gd", "ui/FallScene.gd", "ui/HarborScreen.gdshader", "ui/MachineHUD.gd",
    "ui/RescueHUD.gd", "ui/VisorFeed.gd",
    "world/HarborDepth.gd", "world/Stage.gd",
)
SHARED = {
    "save/CampaignProgress.gd": "5c65f293ece5439da146478a223bc7865168d2f38de160913a976bd42b46c60d",
    "ui/CrtScreen.gdshader": "97d06732786336d2484b85ba8df2955521fb536e4c0d6cd8e3f7345d5b01005e",
}
# The five original runtime sheets approved for this game, not the source pack.
CAST = {
    "milo": "ca90ef54cf71e728bd40a77a2ec5d7cca389c6fc8807e9cb5ee888b916696ed2",
    "act": "1743ed3075250c6fbf88ebad020adc9d54b0f265a9b379813d80599da51040c6",
    "offer": "19b96031fef6456d7dd8e7e0798fd7bc6df1485645a4ceb19e013f9b52aeffb3",
    "friend": "608322e7f7c8932087332e0b43e56ba5f6a1f715e541036c81778214e84cc6af",
    "foreman": "e696a032130995feb57b45522ebef2c23f914c991f6745b3cd34d45a4c5e2aa0",
}
NOTICES = {
    "LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
    "COPYRIGHT.txt": "2039020f520ebd55592070ede2ef38dfbc28a6550140008da004143872789e5d",
}
EXPORTED = {
    "index.html", "index.js", "index.wasm", "index.pck", "index.png",
    "index.icon.png", "index.apple-touch-icon.png", "index.audio.worklet.js",
    "index.audio.position.worklet.js",
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def source(name, expected=None):
    path = ROOT / name
    if not path.is_file() or not path.resolve().is_relative_to(ROOT):
        raise ValueError(f"Missing or redirected input: {name}")
    data = path.read_bytes()
    if path.suffix != ".png":
        data = data.replace(b"\r\n", b"\n")
    if expected and digest(data) != expected:
        raise ValueError(f"Review changed shared input: {name}")
    return data


def freeze(folder):
    # Never import the working game, copy its cache, or fall back to local media.
    files = {name: source(f"MachineGame/{name}") for name in RUNTIME}
    files["export_presets.cfg"] = source("Pages/export_presets.cfg")
    for name, expected in SHARED.items():
        data = source(f"AlphaGame/{name}", expected)
        if name.endswith("CampaignProgress.gd"):
            data = data.replace(b'"bp18-30-v1"', b'"blindfold-pages-v1"')
        files[f"shared/{Path(name).name}"] = data

    for name, expected in CAST.items():
        files[f"assets/parcel/art/{name}.png"] = source(f"AlphaAssets/game/art/{name}.png", expected)

    folder.mkdir()
    for name, data in files.items():
        path = folder / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    return {name: digest(data) for name, data in files.items()}


def engine_command(args, run):
    if args.godot:
        return [str(args.godot.resolve(strict=True)), "--path", str(run / "source")]
    return [sys.executable, "-B", str(TOOLS / "godot.py"), "launch", "--version", GODOT,
            "--state-dir", str(run / "tool-state"), str(run / "source"), "--"]


def invoke(command, log, *flags):
    with log.open("xb") as output:
        proc = subprocess.run([*command, *flags], stdout=output, stderr=subprocess.STDOUT,
                              timeout=480 if log.name == "courses.log" else 300, check=False)
    text = log.read_text(encoding="utf-8", errors="replace")
    if proc.returncode or re.search(r"(?m)^\s*(?:ERROR|SCRIPT ERROR|FATAL):", text):
        print(text[-4000:], file=sys.stderr)
        raise RuntimeError(f"Godot failed ({proc.returncode}): {log.name}")
    return text.strip()


def package(run, notices, revision):
    web = run / "web"
    if {file.name for file in web.iterdir()} != EXPORTED:
        raise ValueError("Unexpected Web template output.")
    html = (web / "index.html").read_text(encoding="utf-8")
    if 'src="pages.js"' not in html or '"canvasResizePolicy":0' not in html \
            or not re.search(r"GODOT_THREADS_ENABLED\s*=\s*false", html) or "youtube.com" in html:
        raise ValueError("Expected the single-threaded, SDK-free Pages shell.")
    if (web / "index.wasm").read_bytes()[:4] != b"\0asm" or (web / "index.pck").read_bytes()[:4] != b"GDPC":
        raise ValueError("Invalid engine or game payload.")
    for name, expected in NOTICES.items():
        data = (notices / name).read_bytes()
        if digest(data) != expected:
            raise ValueError(f"Unexpected Godot notice: {name}")
        (web / ("GODOT-" + name)).write_bytes(data)
    for name in ("pages.js", "pages.css", "credits.txt"):
        (web / name).write_bytes(source("Pages/" + name))
    shutil.copyfile(run / "source" / "art" / "Title.svg", web / "title.svg")
    hashes = {}
    for path in sorted(web.iterdir()):
        if not path.is_file() or path.is_symlink() or not path.stat().st_size:
            raise ValueError(f"Invalid static payload: {path.name}")
        hashes[path.name] = digest(path.read_bytes())
    record = {"revision": revision, "engine": VERSION, "sha256": hashes}
    (web / "build.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    with ZipFile(run / "pages.zip", "x", ZIP_DEFLATED, compresslevel=6) as archive:
        for item in sorted(web.iterdir()):
            archive.write(item, item.name)
    with ZipFile(run / "pages.zip") as archive:
        if set(archive.namelist()) != {*hashes, "build.json"} or any(
                archive.read(name) != (web / name).read_bytes() for name in archive.namelist()):
            raise ValueError("ZIP differs from the deploy directory.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="new directory, never an existing export")
    parser.add_argument("--godot", type=Path, help="4.5.1 editor with matching templates (CI)")
    parser.add_argument("--notices", type=Path, default=TOOLS / "versions" / GODOT / "notices")
    args = parser.parse_args()
    run = (args.out or ROOT / "AlphaBuilds" / f"pages-{uuid4().hex[:12]}").resolve()
    if run.is_relative_to(ROOT / "MachineGame"):
        raise ValueError("Build outside the working game.")
    run.mkdir(parents=True)
    print(f"Freezing Pages source in {run}", flush=True)
    snapshot = freeze(run / "source")
    (run / "source.json").write_text(json.dumps(snapshot, indent=2) + "\n", encoding="utf-8")
    command = engine_command(args, run)
    if invoke(command, run / "version.log", "--version") != VERSION:
        raise ValueError(f"Expected {VERSION}.")
    invoke(command, run / "import.log", "--headless", "--editor", "--import")
    # Run against the frozen game's resources, without putting a test driver in the pack.
    tests = ROOT / "MachineGame" / "tests"
    admission = invoke(command, run / "courses.log", "--headless", "--script", str(tests / "verify_director.gd"))
    if "Director: 100 admitted" not in admission or not admission.endswith("0 failures."):
        raise ValueError(f"Course verification did not finish:\n{admission[-1200:]}")
    for fixture in ("feel", "touch", "powers", "results", "difficulty"):
        checks = invoke(command, run / f"{fixture}.log", "--headless", "--script",
                        str(tests / f"verify_{fixture}.gd"), "--", "--transient")
        if fixture.capitalize() not in checks or not checks.endswith("0 failures."):
            raise ValueError(f"{fixture} checks did not finish:\n{checks[-1200:]}")
    test = tests / "verify_brothers.gd"
    result = invoke(command, run / "smoke.log", "--headless", "--script", str(test),
                    "--", "--transient", "--sample")
    if not re.search(r"Brothers: 6 rooms, 72 gesture releases, 66 rides, .* 0 failures\.", result) \
            or "Endless: 4 clears, 48 gesture releases" not in result:
        raise ValueError(f"Controller smoke did not finish:\n{result[-1200:]}")
    (run / "web").mkdir()
    invoke(command, run / "export.log", "--headless", "--export-release", PRESET,
           str(run / "web" / "index.html"))
    if any(digest((run / "source" / name).read_bytes()) != sha for name, sha in snapshot.items()):
        raise ValueError("A frozen runtime input changed during export.")
    revision = os.environ.get("GITHUB_SHA", "local")
    if revision != "local" and not re.fullmatch("[a-f0-9]{40}", revision):
        raise ValueError("Unexpected build revision.")
    package(run, args.notices, revision)
    print(f"{len(snapshot)} inputs; {result.splitlines()[-1]}")
    print(f"Static root: {run / 'web'}\nVerified archive: {run / 'pages.zip'}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        sys.exit(f"Pages build stopped: {error}")
