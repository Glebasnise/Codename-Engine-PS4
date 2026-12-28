#!/usr/bin/env python3
"""Generate the Lime v3 library.json that `lime build` normally creates.
All IDs and paths are relative to engine/assets; Boot.hx supplies /app0/assets.
"""
import json
import os
import sys

IMAGE = {".png", ".jpg", ".jpeg", ".gif", ".bmp", ".webp", ".svg"}
SOUND = {".ogg", ".mp3", ".wav", ".aif", ".aiff", ".flac"}
FONT = {".ttf", ".otf"}
TEXT = {
    ".txt", ".xml", ".json", ".hx", ".hxs", ".csv", ".ini", ".cfg",
    ".md", ".fnt", ".atlas", ".frag", ".vert", ".glsl", ".yaml", ".yml",
}


def asset_type(path):
    ext = os.path.splitext(path)[1].lower()
    if ext in IMAGE:
        return "IMAGE"
    if ext in SOUND:
        return "SOUND"
    if ext in FONT:
        return "FONT"
    if ext in TEXT:
        return "TEXT"
    return "BINARY"


def main(root):
    root = os.path.abspath(root)
    if not os.path.isdir(root):
        raise SystemExit("asset directory does not exist: " + root)

    assets = []
    for folder, dirs, files in os.walk(root):
        dirs.sort()
        for name in sorted(files):
            full = os.path.join(folder, name)
            rel = os.path.relpath(full, root).replace(os.sep, "/")
            if rel == "library.json":
                continue
            assets.append({
                "id": rel,
                "path": rel,
                "type": asset_type(rel),
                "size": os.path.getsize(full),
                "preload": False,
            })

    if not assets:
        raise SystemExit("no assets found under " + root)
    required = "flixel/images/logo/default.png"
    if not any(item["id"] == required and item["type"] == "IMAGE" for item in assets):
        raise SystemExit("required HaxeFlixel image is missing: " + required)

    manifest = {
        "version": 3,
        "name": "default",
        "libraryType": None,
        "libraryArgs": [],
        "assets": assets,
    }
    out = os.path.join(root, "library.json")
    with open(out, "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, separators=(",", ":"), ensure_ascii=False)
        handle.write("\n")
    print("Wrote %s with %d assets" % (out, len(assets)))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: make-manifest.py ENGINE_ASSETS_DIR")
    main(sys.argv[1])
