#!/usr/bin/env python3
"""Verify and stage the approved campaign runtime media. Run before Godot imports."""

import argparse
import hashlib
import json
import stat
import sys
from pathlib import Path


MEDIA_FILES = (
    "animations/friend.tres",
    "animations/milo.tres",
    "animations/offer.tres",
    "animations/seven.tres",
    "animations/wood.tres",
    "art/address.png",
    "art/aim.png",
    "art/alley.png",
    "art/app_icon.png",
    "art/bedroom.png",
    "art/bin.png",
    "art/chute.png",
    "art/clerk.png",
    "art/controls.png",
    "art/display/letters.fnt",
    "art/display/letters.png",
    "art/exit.png",
    "art/friend.png",
    "art/hard_hat.png",
    "art/home.png",
    "art/letters.png",
    "art/locker.png",
    "art/milo.png",
    "art/offer.png",
    "art/pad.png",
    "art/pane.png",
    "art/pipe.png",
    "art/plant.png",
    "art/port.png",
    "art/rail.png",
    "art/rack.png",
    "art/sewer.png",
    "art/seven.png",
    "art/slip.png",
    "art/soles.png",
    "art/steel.png",
    "art/stripe_gate.png",
    "art/ticket.png",
    "art/tray.png",
    "art/ui_badge.png",
    "art/ui_button.png",
    "art/ui_focus.png",
    "art/ui_panel.png",
    "art/ui_pip.png",
    "art/ui_slot.png",
    "art/wood.png",
    "art/wordmark.png",
    "art/works.png",
    "styles/ui_button-disabled.tres",
    "styles/ui_button-hover.tres",
    "styles/ui_button-normal.tres",
    "styles/ui_button-pressed.tres",
    "styles/ui_button-primary.tres",
    "styles/ui_focus-focus.tres",
    "styles/ui_panel-night.tres",
    "styles/ui_panel-paper.tres",
    "styles/ui_panel-pause.tres",
    "styles/ui_panel-result.tres",
)

AUDIO_FILES = (
    "audio/music/M-HOME-bed-loop.ogg",
    "audio/music/M-WORKS-bed-loop.ogg",
    "audio/music/M-SEWER-bed-loop.ogg",
    "audio/music/M-PLANT-bed-loop.ogg",
    "audio/music/M-BACK-bed-loop.ogg",
    "audio/music/M-REPLY.wav",
    "audio/music/M-PAIR.wav",
    "audio/sfx/F-TAKE.wav",
    "audio/sfx/F-SET.wav",
    "audio/sfx/F-BREAK.wav",
    "audio/sfx/F-MAIL-in.wav",
    "audio/sfx/F-MAIL-rack.wav",
    "audio/sfx/F-RAIL-board.wav",
    "audio/sfx/F-FILE-empty.wav",
    "audio/sfx/F-FILE-loaded.wav",
    "audio/sfx/F-BIN.wav",
)

# Godot marks BMFont page PNGs as skipped; keep the world texture separate.
SOURCE_ALIASES = {
    "art/display/letters.fnt": "art/letters.fnt",
    "art/display/letters.png": "art/letters.png",
}

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_SHA256 = "99d106bfce1f5f036d41b0581488b7cfcd9ac434f7ffd8feb01c7247f57017b0"


def local_path(relative: str) -> Path:
    path = ROOT
    for part in relative.split("/"):
        path /= part
        try:
            info = path.lstat()
        except FileNotFoundError:
            continue
        if stat.S_ISLNK(info.st_mode) or (
            getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT
        ):
            raise ValueError(f"refusing redirected path: {path}")
    return path


def verified_source() -> dict[str, bytes]:
    manifest = local_path("AlphaAssets/manifest.json").read_bytes()
    if hashlib.sha256(manifest).hexdigest() != MANIFEST_SHA256:
        raise ValueError("AlphaAssets/manifest.json does not match frozen creative pass 01")
    receipt = json.loads(manifest)["files"]

    payloads = {}
    for relative in MEDIA_FILES + AUDIO_FILES:
        key = f"game/{SOURCE_ALIASES.get(relative, relative)}"
        record = receipt.get(key)
        if record is None:
            raise ValueError(f"unlisted in the frozen manifest: AlphaAssets/{key}")
        data = local_path(f"AlphaAssets/{key}").read_bytes()
        if len(data) != record["bytes"] or hashlib.sha256(data).hexdigest() != record["sha256"]:
            raise ValueError(f"frozen media mismatch: AlphaAssets/{key}")
        payloads[relative] = data
    return payloads


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check-source", action="store_true", help="check the frozen source, with no writes")
    mode.add_argument("--verify", action="store_true", help="also check staged files, with no writes")
    args = parser.parse_args(argv)

    try:
        payloads = verified_source()
        if args.check_source:
            print(f"Verified {len(payloads)} approved source files; nothing copied.")
            return 0

        paths = {name: local_path(f"AlphaGame/assets/parcel/{name}") for name in payloads}
        if not args.verify:
            missing = []
            for name, path in paths.items():
                if path.exists():
                    if path.read_bytes() != payloads[name]:
                        raise ValueError(f"refusing to overwrite changed staged media: {path}")
                else:
                    missing.append((name, path))
            for name, path in missing:
                path.parent.mkdir(parents=True, exist_ok=True)
                with path.open("xb") as stream:
                    stream.write(payloads[name])

        for name, path in paths.items():
            if path.read_bytes() != payloads[name]:
                raise ValueError(f"staged media mismatch: AlphaGame/assets/parcel/{name}")
    except (OSError, ValueError, KeyError) as error:
        print(f"stage_alpha_media: {error}", file=sys.stderr)
        return 1

    print(f"Verified {len(payloads)} staged files in AlphaGame/assets/parcel.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
