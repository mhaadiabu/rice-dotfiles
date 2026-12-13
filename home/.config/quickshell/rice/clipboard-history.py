#!/usr/bin/env python3
"""Describe cliphist entries and cache private thumbnails for the clipboard picker."""
import json
import os
from pathlib import Path
import re
import subprocess
from urllib.parse import unquote


def history():
    try:
        result = subprocess.run(["cliphist", "list"], capture_output=True, text=True)
    except FileNotFoundError:
        return []
    if result.returncode:
        return []
    cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "rice/clipboard"
    cache.mkdir(parents=True, exist_ok=True, mode=0o700)
    cache.chmod(0o700)
    items = []
    previews = set()
    for line in result.stdout.splitlines():
        identifier, separator, preview = line.partition("\t")
        if not separator or not identifier.isdecimal():
            continue
        item = {"id": identifier, "name": preview, "kind": "Text", "detail": "", "url": ""}
        binary = re.fullmatch(r"\[\[ binary data (.+?) (\w+)(?: (\d+)x(\d+))? \]\]", preview)
        if binary:
            size, extension, width, height = binary.groups()
            item.update(name=f"{extension.upper()} image" if width else f"{extension.upper()} file",
                        kind=extension.upper(), detail=f"{width} × {height} · {size}" if width else size)
            if width and extension.lower() in {"png", "jpg", "jpeg", "webp", "gif", "bmp"}:
                path = cache / f"{identifier}.{extension.lower()}"
                previews.add(path.name)
                if not path.exists():
                    decoded = subprocess.run(["cliphist", "decode"], input=identifier.encode(), capture_output=True)
                    if decoded.returncode == 0:
                        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
                        with os.fdopen(fd, "wb") as output:
                            output.write(decoded.stdout)
                if path.exists():
                    item["url"] = path.as_uri()
        elif preview.startswith(("file://", "x-special/gnome-copied-files", "copy file://", "cut file://")):
            item.update(kind="Files", name=unquote(preview))
        elif re.match(r"https?://\S+$", preview):
            item["kind"] = "Link"
        items.append(item)
    # Cached copies follow history deletion rather than keeping images indefinitely.
    for path in cache.iterdir():
        if re.fullmatch(r"\d+\.(png|jpg|jpeg|webp|gif|bmp)", path.name) and path.name not in previews:
            path.unlink(missing_ok=True)
    return items


if __name__ == "__main__":
    print(json.dumps(history()))
