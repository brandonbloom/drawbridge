# /// script
# requires-python = ">=3.11"
# dependencies = ["icalendar==6.3.2"]
# ///
"""Parse the actual proposed bytes with an independent iCalendar implementation."""

import json
import subprocess
import uuid
from datetime import datetime, timezone

from icalendar import Calendar

workspace = str(uuid.uuid4())


def publication(example):
    review = json.loads(subprocess.check_output([
        "drawbridge", "plan", "--workspace", workspace, "--example", example, "--json",
    ]))
    return Calendar.from_ical(review["masked"].encode())


def at(hour):
    return datetime(2026, 1, 1, hour, tzinfo=timezone.utc)


agenda = publication("agenda")
events = agenda.walk("VEVENT")
assert len(events) == 2
assert str(events[0]["summary"]) == "Flight UA123 · Confirmation •••"
assert str(events[1]["summary"]) == "Check in, gate B"
assert events[0]["dtstart"].dt == at(14)
assert events[0]["dtend"].dt == at(15)
assert all("description" not in event for event in events)

availability = publication("availability")
assert not availability.walk("VEVENT")
busy, = availability.walk("VFREEBUSY")
assert busy["dtstart"].dt == at(13)
assert busy["dtend"].dt == at(16)
periods = busy["freebusy"]
assert all(period.params["FBTYPE"] == "FREE" for period in periods)
assert [period.dt for period in periods] == [(at(13), at(14)), (at(15), at(16))]
print("Independent iCalendar check passed · two events, two free intervals")
