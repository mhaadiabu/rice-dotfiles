#!/usr/bin/env python3
"""Report new captures after the writer closes the file or moves it into place."""
from collections import deque
import json
from pathlib import Path

from gi.repository import Gio, GLib

home = Path.home()
seen = deque(maxlen=64)
monitors = []


def changed(monitor, file, other, event):
    if event == Gio.FileMonitorEvent.RENAMED:
        if not other or not file.get_basename().startswith("."):
            return
        file = other
    elif event not in (Gio.FileMonitorEvent.CHANGES_DONE_HINT, Gio.FileMonitorEvent.MOVED_IN):
        return
    path = Path(file.get_path())
    if path.name.startswith(".") or path.is_symlink() or not path.is_file():
        return
    suffix = path.suffix.lower()
    video = suffix in (".mp4", ".webm", ".mkv", ".mov")
    if not video and suffix not in (".png", ".jpg", ".jpeg", ".webp"):
        return
    try:
        stat = path.stat()
    except OSError:
        return
    key = (stat.st_ino, stat.st_mtime_ns)
    if not stat.st_size or key in seen:
        return
    seen.append(key)
    print(json.dumps(dict(path=str(path), uri=path.as_uri(), name=path.name, video=video)), flush=True)


for directory in (home / "Pictures/Screenshots", home / ".config/openscreen/recordings", home / "Videos/gpu-screenrecordings"):
    watcher = Gio.File.new_for_path(str(directory)).monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, None)
    watcher.connect("changed", changed)
    monitors.append(watcher)

GLib.MainLoop().run()
