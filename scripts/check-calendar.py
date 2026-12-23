# /// script
# requires-python = ">=3.11"
# dependencies = ["icalendar==6.3.2"]
# ///
"""Parse the actual proposed bytes with an independent iCalendar implementation."""

import json
import subprocess
import uuid
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

from icalendar import Calendar

workspace = str(uuid.uuid4())


def publication(example):
    review = json.loads(subprocess.check_output([
        "drawbridge", "plan", "--workspace", workspace, "--example", example, "--json",
    ]))
    return Calendar.from_ical(review["masked"].encode())


def at(day, hour, minute=0):
    return datetime(2026, 3, day, hour, minute, tzinfo=timezone.utc)


agenda = publication("agenda")
events = agenda.walk("VEVENT")
assert len(events) == 5
assert str(events[0]["summary"]) == "Flight UA123 · Confirmation •••"
assert str(events[1]["summary"]) == "Check in, gate B"
assert events[0]["dtstart"].dt == at(7, 14)
assert events[0]["dtend"].dt == at(7, 15)
zone = ZoneInfo("America/New_York")
assert [event["dtstart"].dt.astimezone(zone) for event in events[2:]] == [
    datetime(2026, 3, 7, 11, tzinfo=zone),
    datetime(2026, 3, 8, 11, tzinfo=zone),
    datetime(2026, 3, 9, 13, tzinfo=zone),
]
assert str(events[4]["summary"]) == "Studio practice · Meeting passcode •••"
assert len({event["uid"] for event in events}) == 5
assert all("description" not in event for event in events)

availability = publication("availability")
assert not availability.walk("VEVENT")
busy, = availability.walk("VFREEBUSY")
assert busy["dtstart"].dt == at(7, 13)
assert busy["dtend"].dt == at(10, 18)
periods = busy["freebusy"]
assert all(period.params["FBTYPE"] == "FREE" for period in periods)
assert [period.dt for period in periods] == [
    (at(7, 13), at(7, 14)),
    (at(7, 15), at(7, 16)),
    (at(7, 16, 30), at(8, 15)),
    (at(8, 15, 30), at(9, 17)),
    (at(9, 17, 30), at(10, 18)),
]
print("Independent iCalendar check passed · five events, five free intervals")
