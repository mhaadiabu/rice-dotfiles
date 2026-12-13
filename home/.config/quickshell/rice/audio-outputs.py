#!/usr/bin/env python3
"""Expose physical playback routes, including jacks on another card profile."""
import json
import os
from pathlib import Path
import subprocess
import sys
import time


def pulse(*args):
    return subprocess.check_output(["pactl", *args], text=True, timeout=4,
                                   env={**os.environ, "LC_ALL": "C"}).strip()


def devices(kind):
    return json.loads(pulse("-f", "json", "list", kind))


def display_connected(props):
    # Pro audio exposes HDMI sinks even with nothing plugged into the card.
    card = props.get("alsa.card", "")
    if not card.isdigit():
        return True
    reports = list(Path("/proc/asound/card" + card).glob("eld*"))
    return not reports or any("monitor_present 1" in " ".join(p.read_text().split()) for p in reports)


def routes():
    default = pulse("get-default-sink")
    cards = {str(c["index"]): c for c in devices("cards")}
    for sink in devices("sinks"):
        props = sink["properties"]
        card = cards.get(props.get("device.id"), {})
        active = default == sink["name"]
        ports = {p["name"]: p for p in sink["ports"]}
        # Some laptop jacks only exist on the stereo profile. Preserve the mic.
        if card and ("analog-output-speaker" in ports or "analog-output-headphones" in ports):
            for key in ("analog-output-speaker", "analog-output-headphones"):
                if key in card["ports"] and key not in ports:
                    port = card["ports"][key]
                    _, separator, mic = card["active_profile"].partition("+")
                    profile = "output:analog-stereo" + separator + mic
                    if profile in port["profiles"]:
                        ports[key] = dict(port, name=key, profile=profile)
        if not ports:
            ports[""] = {}
        for key, port in ports.items():
            hdmi = props.get("alsa.id") == "HDMI" or "hdmi" in key
            name = port.get("description") or sink["description"]
            available = port.get("availability") != "not available"
            if hdmi and not key:
                name = props.get("alsa.name", name)
                available = display_connected(props)
            if sink["name"].startswith("bluez_"):
                name = sink["description"]
            current = active and (not key or key == sink["active_port"])
            yield dict(name=name, sink=sink["name"], port=key, active=current,
                       available=available, card=card.get("name", ""), profile=port.get("profile", ""),
                       glyph="display" if hdmi else "headphones" if "headphone" in key else "sound")


def select(sink, port):
    route = next(r for r in routes() if r["sink"] == sink and r["port"] == port and r["available"])
    if route["profile"]:
        pulse("set-card-profile", route["card"], route["profile"])
        for _ in range(15):
            match = next((r for r in routes() if r["card"] == route["card"] and
                          r["port"] == port and not r["profile"]), None)
            if match:
                sink = match["sink"]
                break
            time.sleep(.1)
        else:
            raise RuntimeError("New output did not appear")
    if port:
        pulse("set-sink-port", sink, port)
    pulse("set-default-sink", sink)


if __name__ == "__main__":
    if len(sys.argv) == 3:
        select(*sys.argv[1:])
    else:
        print(json.dumps(list(routes())))
