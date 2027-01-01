"""Build the local YouTube Playables Endless candidate and its provenance receipt."""

import argparse
import json
from pathlib import Path
import re
import subprocess
import sys
from uuid import uuid4
from zipfile import BadZipFile, ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo
from zlib import crc32

from build_pages import CAST, GODOT, NOTICES, ROOT, RUNTIME, SHARED, TOOLS, VERSION
from build_pages import digest, engine_command, invoke, source

PRESET = "YouTube Playables Endless"
HOST_ROOT = "YouTubePlayables"
SHELL = "endless_shell.html"
HOST = ("host.js", "wasm.js")
SDK = "https://www.youtube.com/game_api/v1"
FAQ = "https://developers.google.com/youtube/gaming/playables/support/certification_faq"
TEMPLATE = "web_nothreads_release.zip"
TEMPLATE_SHA = "7f6c5efc9952f6f02509adfb92298161c0152a1f6a81c0bf9b9f4f913676e9c8"
STOCK = {
    "index.js": "8a7c7d57f7da69bb71da9de302480b87e4c7ecb467ce643665b4a288683cd18f",
    "index.wasm": "6498359ba889796a0d95a2f71113ac184badc0f2d84cf28f4103c7e399d2d547",
    "index.audio.worklet.js": "5b476a9c9ce642c0ee4256436d1bc31d9c38f868aca0f9a8e2a57c18d2dec2a3",
    "index.audio.position.worklet.js": "be33985bc7160d6bf9646f259cd86b259cd67b02ccb297ee5c44f8ac84327bc8",
}
WASM_BYTES = 38_034_280
WASM_CRC = 0xDFD3AE5F
MIB = 1024 * 1024
WASM_ZIP_LIMIT = 10 * MIB
FILE_LIMIT = 30 * MIB
INITIAL_TARGET = 15 * MIB
EXPORT = {*STOCK, "index.html", "index.pck"}
NOTICE_FILES = {f"GODOT-{name}" for name in NOTICES}
PACK = (EXPORT - {"index.wasm"}) | {*HOST, *NOTICE_FILES, "index.wasm.zip", "credits.txt"}

CREDITS = """Blindfold Platformer | Watch My Feet — Endless
Game by Zanark. Built with Godot 4.5.1.

Uses the existing five character sheets, procedural scenery and synthesized
music from the brothers campaign. The reference downloads, jam font, old
exports and private review material are not included.

Original jam acknowledgements:
Character reference: RCXNO / COLEVID-19
https://rcxno.itch.io/pixel-character-animations-and-more
Industrial art reference: Just A Cookie
https://just-a-cookie.itch.io/idnustrial-platformer-asset-pack

Godot Engine license: GODOT-LICENSE.txt
Godot third-party notices: GODOT-COPYRIGHT.txt
"""

LOADER = b"preloader.loadPromise(`${loadPath}.wasm`, size, true)"
PLAYABLES_LOADER = b"window.PlayablesEndless.takeWasm(`${loadPath}.wasm`)"
KEYBOARD = (
    b"function _godot_js_input_key_cb(callback,code,key){const func=GodotRuntime.get_func(callback);"
    b"function key_cb(pressed,evt){const modifiers=GodotInput.getModifiers(evt);"
    b"GodotRuntime.stringToHeap(evt.code,code,32);GodotRuntime.stringToHeap(evt.key,key,32);"
    b"func(pressed,evt.repeat,modifiers);evt.preventDefault()}"
)
KEYBOARD_ESCAPE = KEYBOARD.replace(b"evt.preventDefault()", b'if(evt.key!=="Escape")evt.preventDefault()')


def write_files(folder, files):
    folder.mkdir()
    for name, data in sorted(files.items()):
        file = folder / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(data)
    return {name: digest(data) for name, data in sorted(files.items())}


def write_json(path, data):
    path.write_bytes((json.dumps(data, indent=2) + "\n").encode("utf-8"))


def freeze(run):
    if "campaign/PlayablesProgress.gd" not in RUNTIME:
        raise ValueError("PlayablesProgress.gd is missing from the shared runtime allowlist.")
    runtime = {name: source(f"MachineGame/{name}") for name in RUNTIME}
    runtime.update({f"shared/{Path(name).name}": source(f"AlphaGame/{name}", expected)
                    for name, expected in SHARED.items()})
    runtime.update({f"assets/parcel/art/{name}.png": source(f"AlphaAssets/game/art/{name}.png", expected)
                    for name, expected in CAST.items()})
    for name in ("export_presets.cfg", SHELL):
        runtime[name] = source(f"{HOST_ROOT}/{name}")
    preset = runtime["export_presets.cfg"].decode("utf-8").splitlines()
    required = {
        f'name="{PRESET}"', 'platform="Web"', 'custom_features="parcel_portrait,yt_endless"',
        'custom_template/debug=""', 'custom_template/release=""',
        "variant/extensions_support=false", "variant/thread_support=false", "html/export_icon=false",
        f'html/custom_html_shell="res://{SHELL}"', "html/canvas_resize_policy=0",
        "html/experimental_virtual_keyboard=false", "progressive_web_app/enabled=false",
    }
    if preset.count('[preset.0]') != 1 or not required.issubset(preset):
        raise ValueError("Expected the portrait, nonthreaded YouTube export preset.")
    host = {name: source(f"{HOST_ROOT}/{name}") for name in HOST}
    return write_files(run / "source", runtime), write_files(run / "host", host)


def read_notices(folder):
    files = {}
    for name, expected in NOTICES.items():
        data = (folder / name).read_bytes()
        if digest(data) != expected:
            raise ValueError(f"Unexpected Godot notice: {name}")
        files[f"GODOT-{name}"] = data
    return files


def read_export(export):
    paths = {item.name: item for item in export.iterdir()}
    if set(paths) not in (EXPORT, EXPORT | {"index.png"}):
        raise ValueError(f"Unexpected Godot export files: {', '.join(sorted(paths))}")
    if any(not path.is_file() or path.is_symlink() or not path.stat().st_size for path in paths.values()):
        raise ValueError("Unexpected empty or redirected Godot output.")
    files = {name: paths[name].read_bytes() for name in EXPORT}
    for name, expected in STOCK.items():
        if digest(files[name]) != expected:
            raise ValueError(f"Stock Godot template pin failed: {name}")
    html = files["index.html"].decode("utf-8")
    if re.findall(r'<script\b[^>]*\bsrc="([^"]+)"', html) != [SDK, "wasm.js", "host.js"] or \
            'data-engine="index.js" data-threads="false"' not in html or \
            any(name in html for name in ("index.png", "pages.js", "serviceWorker")):
        raise ValueError("Expected only the YouTube SDK and the Playables shell in index.html.")
    match = re.search(r'<script type="application/json" id="godot-config">([^<]+)</script>', html)
    config = json.loads(match[1]) if match else {}
    if config.get("executable") != "index" or config.get("canvasResizePolicy") != 0 or \
            config.get("fileSizes") != {"index.pck": len(files["index.pck"]), "index.wasm": WASM_BYTES}:
        raise ValueError("Unexpected Godot loader configuration.")
    if not files["index.pck"].startswith(b"GDPC"):
        raise ValueError("Invalid Godot project pack.")
    raw = files["index.wasm"]
    if len(raw) != WASM_BYTES or not raw.startswith(b"\x00asm\x01\x00\x00\x00") or crc32(raw) != WASM_CRC:
        raise ValueError("Invalid stock WebAssembly payload.")
    return files


def patch_engine(stock):
    if digest(stock) != STOCK["index.js"]:
        raise ValueError("Stock Godot loader pin failed before patching.")
    for original, replacement in ((LOADER, PLAYABLES_LOADER), (KEYBOARD, KEYBOARD_ESCAPE)):
        if stock.count(original) != 1 or replacement in stock:
            raise ValueError("Expected exactly one stock Godot patch location.")
        stock = stock.replace(original, replacement, 1)
    return stock


def entry(archive, name, data, stored=False):
    item = ZipInfo(name)
    item.create_system = 3
    item.external_attr = 0o100644 << 16
    archive.writestr(item, data, ZIP_STORED if stored else ZIP_DEFLATED, compresslevel=9)


def write_wasm_zip(path, raw):
    with ZipFile(path, "x", allowZip64=False) as archive:
        entry(archive, "index.wasm", raw)
    with ZipFile(path) as archive:
        entries = archive.infolist()
        if len(entries) != 1:
            raise ValueError("Expected exactly one DEFLATE entry in the WASM ZIP.")
        item = entries[0]
        if item.filename != "index.wasm" or item.compress_type != ZIP_DEFLATED or item.flag_bits or \
                item.extract_version != 20 or item.extra or item.comment or archive.comment or \
                item.file_size != WASM_BYTES or item.CRC != WASM_CRC or archive.read(item) != raw:
            raise ValueError("WASM ZIP does not contain the exact unmodified engine.")
        if path.stat().st_size > WASM_ZIP_LIMIT:
            raise ValueError("WASM ZIP exceeds the browser loader's size bound.")
        return item.compress_size


def frozen_bytes(folder, name, expected):
    path = folder / name
    data = path.read_bytes()
    if path.is_symlink() or not path.resolve().is_relative_to(folder) or digest(data) != expected:
        raise ValueError(f"Frozen input changed: {name}")
    return data


def package(run, runtime, host, notices):
    for name, expected in runtime.items():
        frozen_bytes(run / "source", name, expected)
    files = read_export(run / "export")
    raw = files.pop("index.wasm")
    files["index.js"] = patch_engine(files["index.js"])
    files.update({name: frozen_bytes(run / "host", name, expected) for name, expected in host.items()})
    files.update(notices)
    files["credits.txt"] = CREDITS.encode("utf-8")
    web = run / "web"
    write_files(web, files)
    wasm_zip = web / "index.wasm.zip"
    deflate_bytes = write_wasm_zip(wasm_zip, raw)
    files[wasm_zip.name] = wasm_zip.read_bytes()
    if files.keys() != PACK or any(not re.fullmatch(r"[A-Za-z0-9_.-]+", name) for name in files):
        raise ValueError("Playables package does not match its flat allowlist.")
    largest, largest_size = max(((name, len(data)) for name, data in files.items()), key=lambda pair: pair[1])
    total = sum(map(len, files.values()))
    if largest_size >= FILE_LIMIT or total >= INITIAL_TARGET:
        raise ValueError(f"Playables size gate failed: {largest}={largest_size:,} bytes, total={total:,} bytes.")

    upload = run / "playables.zip"
    with ZipFile(upload, "x", allowZip64=False) as archive:
        for name, data in sorted(files.items()):
            entry(archive, name, data, stored=name == wasm_zip.name)
    with ZipFile(upload) as archive:
        if archive.namelist() != sorted(PACK) or any(
                archive.read(name) != data or (web / name).read_bytes() != data for name, data in files.items()):
            raise ValueError("Upload ZIP differs from the verified static directory.")

    record = {
        "target": PRESET,
        "assetPolicy": "BP-04 and BP-29: exact original five sheets only; no reference packs or portal media.",
        "approvedSpriteSha256": CAST,
        "notices": {
            "gameCredits": "credits.txt",
            "engineLicense": "GODOT-LICENSE.txt",
            "engineThirdPartyNotices": "GODOT-COPYRIGHT.txt",
            "expectedSha256": {name: digest(data) for name, data in sorted(notices.items())},
            "reference": "https://github.com/godotengine/godot/tree/4.5.1-stable",
        },
        "engine": {
            "version": VERSION,
            "template": TEMPLATE,
            "templateReferenceSha256": TEMPLATE_SHA,
            "stockSha256": STOCK,
            "loaderEdits": ["WASM response handoff", "do not preventDefault on canvas Escape"],
        },
        "hostSha256": host,
        "sourceManifestSha256": digest((run / "source.json").read_bytes()),
        "files": {name: {"bytes": len(data), "sha256": digest(data)} for name, data in sorted(files.items())},
        "wasm": {"entry": "index.wasm", "bytes": len(raw), "crc32": f"{WASM_CRC:08x}",
                 "sha256": digest(raw), "method": "DEFLATE", "compressedEntryBytes": deflate_bytes,
                 "archiveBytes": len(files[wasm_zip.name]), "byteIdentical": True,
                 "precompressionReference": FAQ},
        "sizeGate": {"largestFile": largest, "largestFileBytes": largest_size, "perFileLimitBytes": FILE_LIMIT,
                     "allStaticBytes": total, "initialTargetBytes": INITIAL_TARGET,
                     "initialScope": "All package files once, uncompressed HTTP; excludes the host SDK and retries. "
                                     "Not a portal measurement."},
        "uploadZip": {"bytes": upload.stat().st_size, "sha256": digest(upload.read_bytes())},
    }
    write_json(run / "manifest.json", record)
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="new build directory under AlphaBuilds")
    parser.add_argument("--godot", type=Path, help="4.5.1 editor with matching templates")
    parser.add_argument("--notices", type=Path, default=TOOLS / "versions" / GODOT / "notices")
    args = parser.parse_args()
    builds = ROOT / "AlphaBuilds"
    run = (args.out or builds / f"playables-{uuid4().hex[:12]}").resolve()
    if run == builds or not run.is_relative_to(builds):
        raise ValueError("Build in a new directory under the local AlphaBuilds folder.")
    notices = read_notices(args.notices)
    run.mkdir(parents=True)
    print(f"Freezing Playables source in {run}", flush=True)
    runtime, host = freeze(run)
    write_json(run / "source.json", runtime)
    command = engine_command(args, run)
    if invoke(command, run / "version.log", "--version") != VERSION:
        raise ValueError(f"Expected {VERSION}.")
    invoke(command, run / "import.log", "--headless", "--editor", "--import")
    (run / "export").mkdir()
    invoke(command, run / "export.log", "--headless", "--export-release", PRESET,
           str(run / "export" / "index.html"))
    result = package(run, runtime, host, notices)
    size = result["sizeGate"]
    wasm = result["wasm"]
    print(f"PASS Playables: {len(runtime)} runtime inputs, {len(host)} host files, "
          f"{len(result['files'])} package files.")
    print(f"PASS WASM: {wasm['bytes']:,} raw -> {wasm['archiveBytes']:,} ZIP bytes; "
          f"one DEFLATE entry, exact SHA-256 {wasm['sha256']}.")
    print(f"PASS size: {size['largestFileBytes']:,} largest-file bytes (<30 MiB); "
          f"{size['allStaticBytes']:,} total static bytes (<15 MiB).")
    print(f"Static root: {run / 'web'}\nVerified archive: {run / 'playables.zip'}\nReceipt: {run / 'manifest.json'}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, BadZipFile, subprocess.SubprocessError) as error:
        sys.exit(f"FAIL Playables build stopped: {error}")
