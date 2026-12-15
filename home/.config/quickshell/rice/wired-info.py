#!/usr/bin/env python3
"""Read the active Ethernet profile and link details without requesting secrets."""
import json
import os
import subprocess
import sys


def read(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.DEVNULL,
                                   env={**os.environ, "LC_ALL": "C"}, timeout=5).strip()


def field(name, address=False):
    value = read("nmcli", "-g", name, "device", "show", device)
    if value in ("", "--"):
        return ""
    if address:
        return value.splitlines()[0].split("/")[0]
    return value


device = sys.argv[1]
profiles = []
for row in read("nmcli", "-t", "-e", "no", "-f", "NAME,UUID,TYPE,AUTOCONNECT", "connection", "show").splitlines():
    name, uuid, kind, auto = row.rsplit(":", 3)
    if kind == "802-3-ethernet":
        profiles.append(dict(name=name, uuid=uuid, auto=auto == "yes"))
info = dict(saved=profiles)
if device:
    info["uuid"] = field("GENERAL.CON-UUID")
    info["ip"] = field("IP4.ADDRESS", address=True)
    info["gateway"] = field("IP4.GATEWAY", address=True)
profile = next((item for item in profiles if item["uuid"] == info.get("uuid")), None)
if profile is None and len(profiles) == 1:
    profile = profiles[0]
info["profile"] = profile
print(json.dumps(info))
