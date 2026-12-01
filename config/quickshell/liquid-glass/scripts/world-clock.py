#!/usr/bin/env python3
"""Times for the world clock panel.

usage: world-clock.py [--at HH:MM] [TIMEZONE ...]

Prints one JSON object: the home clock, and each timezone's clock at the same
instant. With --at, the instant is today at that home time instead of now.

This is a script rather than QML because QML can only format times in the
system timezone. zoneinfo reads the system tz database, so daylight saving is
right for any date.
"""
import json
import os
import sys
from datetime import datetime
from zoneinfo import ZoneInfo


def home_zone():
    """The system timezone as (IANA name, tzinfo). The name is "" when
    /etc/localtime is not a link into the tz database."""
    path = os.path.realpath("/etc/localtime")
    if "/zoneinfo/" in path:
        name = path.split("/zoneinfo/", 1)[1]
        try:
            return name, ZoneInfo(name)
        except Exception:
            pass
    return "", datetime.now().astimezone().tzinfo


def clock(moment):
    return moment.strftime("%-I:%M %p")


def main():
    args = sys.argv[1:]
    at = None
    if len(args) >= 2 and args[0] == "--at":
        at, args = args[1], args[2:]

    name, zone = home_zone()
    moment = datetime.now(zone)
    if at:
        try:
            hour, minute = (int(part) for part in at.split(":"))
            moment = moment.replace(hour=hour, minute=minute, second=0, microsecond=0)
        except ValueError:
            at = None

    zones = []
    for tz in args:
        try:
            local = moment.astimezone(ZoneInfo(tz))
        except Exception:
            zones.append({"tz": tz, "ok": False})
            continue
        ahead = local.utcoffset() - moment.utcoffset()
        zones.append({
            "tz": tz,
            "ok": True,
            "time": clock(local),
            # Calendar days ahead of home: -1 yesterday, 0 today, 1 tomorrow.
            "day": (local.date() - moment.date()).days,
            # Minutes ahead of home.
            "diff": int(ahead.total_seconds() // 60),
        })

    print(json.dumps({
        "home": {
            "tz": name,
            "time": clock(moment),
            "date": moment.strftime("%A, %B %-d"),
        },
        "at": bool(at),
        "zones": zones,
    }))


if __name__ == "__main__":
    main()
