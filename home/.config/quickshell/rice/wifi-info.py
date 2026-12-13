#!/usr/bin/env python3
"""Read NetworkManager profile IDs and link details without requesting secrets."""
import json
import os
import subprocess
import sys


def read(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.DEVNULL,
                                   env={**os.environ, "LC_ALL": "C"}, timeout=5).strip()


device = sys.argv[1]
profiles = []
for row in read("nmcli", "-t", "-e", "no", "-f", "NAME,UUID,TYPE,AUTOCONNECT", "connection", "show").splitlines():
    name, uuid, kind, auto = row.rsplit(":", 3)
    if kind == "802-11-wireless":
        profiles.append(dict(name=name, uuid=uuid, auto=auto == "yes"))
info = dict(saved=profiles)
if device:
    for key, field in (("uuid", "GENERAL.CON-UUID"), ("ip", "IP4.ADDRESS"), ("gateway", "IP4.GATEWAY")):
        info[key] = read("nmcli", "-g", field, "device", "show", device).split("/")[0]
    try:
        link = read("iw", "dev", device, "link")
        for line in link.splitlines():
            key, _, value = line.strip().partition(":")
            if key == "freq":
                info["band"] = "6 GHz" if float(value) >= 5925 else "5 GHz" if float(value) >= 4900 else "2.4 GHz"
            if key == "tx bitrate":
                info["speed"] = value.split()[0] + " Mbps"
    except (OSError, subprocess.SubprocessError):
        pass
print(json.dumps(info))
