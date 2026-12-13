#!/usr/bin/env python3
"""Read local iCalendar events. Only edit single events created by this shell."""
from datetime import date, datetime, timedelta, timezone
import json
import os
from pathlib import Path
import tempfile
from uuid import UUID, uuid4

from icalendar import Calendar, Event

folder = Path.home() / ".local/share/rice/calendar"
folder.mkdir(mode=0o700, parents=True, exist_ok=True)


def events():
    for path in folder.glob("*.ics"):
        try:
            cal = Calendar.from_ical(path.read_bytes())
            entries = cal.walk("VEVENT")
            for item in entries:
                start = item.decoded("dtstart")
                timed = isinstance(start, datetime)
                end = item.decoded("dtend", start)
                uid = str(item.get("uid", ""))
                editable = (path.name == f"rice-{uid}.ics" and len(entries) == 1
                            and "rrule" not in item and not path.is_symlink())
                yield dict(id=uid if editable else "", title=str(item.get("summary", "Untitled")),
                           day=start.strftime("%Y-%m-%d"), start=start.strftime("%H:%M") if timed else "",
                           end=end.strftime("%H:%M") if timed else "", notes=str(item.get("description", "")))
        except (ValueError, KeyError, OSError):
            continue


def change(data):
    uid = str(UUID(data["id"])) if data.get("id") else str(uuid4())
    path = folder / f"rice-{uid}.ics"
    if data.get("id") and not any(e["id"] == uid for e in events()):
        raise ValueError("This event has changed. Reopen Calendar.")
    if data.get("remove"):
        path.unlink()
        return
    day = date.fromisoformat(data["day"])
    start, end = day, day + timedelta(days=1)
    if data["start"]:
        start, end = (datetime.strptime(f"{day} {data[k]}", "%Y-%m-%d %H:%M") for k in ("start", "end"))
        if end <= start:
            raise ValueError("End time must be after start time.")
    cal = Calendar()
    cal.add("prodid", "-//Rice Desktop//Calendar//EN")
    cal.add("version", "2.0")
    event = Event()
    for key, value in (("uid", uid), ("dtstamp", datetime.now(timezone.utc)), ("summary", data["title"]),
                       ("description", data["notes"]), ("dtstart", start), ("dtend", end)):
        event.add(key, value)
    cal.add_component(event)
    with tempfile.NamedTemporaryFile(dir=folder, delete=False) as tmp:
        tmp.write(cal.to_ical())
    os.replace(tmp.name, path)


try:
    request = json.loads(os.environ.get("RICE_EVENT", "{}"))
    if request:
        change(request)
    print(json.dumps({"events": sorted(events(), key=lambda item: (item["day"], item["start"]))}))
except ValueError as error:
    print(json.dumps({"error": "Check the date and times." if "time data" in str(error) else str(error)}))
except OSError:
    print(json.dumps({"error": "Couldn’t access the local calendar."}))
