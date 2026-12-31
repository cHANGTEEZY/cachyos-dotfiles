#!/usr/bin/env python3
"""Apply a monitor arrangement live and persist it to hypr/modules/monitors.lua.

Called from the control center's Display section (the drag-to-arrange canvas).
Takes one argument: a JSON array of monitor descriptions, e.g.

    [{"name": "eDP-1", "mode": "1920x1080@60.05Hz", "position": "1920x200",
      "scale": "1.25", "transform": 0}, ...]

Each entry is pushed live with `hyprctl keyword monitor`, then written back
into the matching `hl.monitor({ ... })` block in monitors.lua so the layout
survives a reload. Monitors with no block yet (e.g. a display that Hyprland
picked up automatically) get one appended. The file is created on the first
save; hyprland.lua loads it after its own monitor block.
"""

import json
import os
import re
import subprocess
import sys

MONITORS_LUA = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "hypr/modules/monitors.lua")

HEADER = "-- Saved by the Control Center's Display page. Delete this file to go back to hyprland.lua.\n"

# Matches a whole `hl.monitor({ ... })` call, body captured.
BLOCK_RE = re.compile(r"hl\.monitor\(\{(.*?)\n\}\)", re.DOTALL)


def apply_live(mon):
    """Push one monitor through hyprctl.

    This config uses the Lua parser, where `hyprctl keyword` is rejected
    ("keyword can't work with non-legacy parsers, use eval") — so the update
    goes through `hyprctl eval` as an `hl.monitor` call, the same form
    monitors.lua uses. Hyprland has no position-only setter either way, so the
    whole monitor description has to be restated.
    """
    lua = (
        'hl.monitor({{ output = "{name}", mode = "{mode}", '
        'position = "{position}", scale = "{scale}", transform = {transform} }})'
    ).format(**mon)
    subprocess.run(["hyprctl", "eval", lua], check=False, capture_output=True)


# Values are written quoted except `transform`, which is a plain integer.
QUOTED = ("mode", "position", "scale")


def field(body, key, quoted=True):
    pattern = r'%s\s*=\s*"([^"]*)"' if quoted else r"%s\s*=\s*(-?\d+)"
    return re.search(pattern % key, body)


def persist(text, mon):
    """Write this monitor's settings into its monitors.lua block, appending a
    block if the output doesn't have one yet (e.g. a display Hyprland picked
    up automatically)."""
    for match in BLOCK_RE.finditer(text):
        body = match.group(1)
        out = field(body, "output")
        if not out or out.group(1) != mon["name"]:
            continue
        for key in ("mode", "position", "scale", "transform"):
            quoted = key in QUOTED
            value = str(mon[key])
            found = field(body, key, quoted)
            if found:
                body = body[:found.start(1)] + value + body[found.end(1):]
            else:
                # Missing key — add it as a new line at the end of the block.
                line = ('\t%s = "%s",' if quoted else "\t%s = %s,") % (key, value)
                body = body.rstrip() + "\n" + line
        return text[:match.start(1)] + body + text[match.end(1):]

    block = (
        '\nhl.monitor({\n'
        '\toutput = "%(name)s",\n'
        '\tmode = "%(mode)s",\n'
        '\tposition = "%(position)s",\n'
        '\tscale = "%(scale)s",\n'
        '\ttransform = %(transform)s,\n'
        '})\n'
    ) % mon
    # Append after the last existing hl.monitor block so the monitor
    # declarations stay grouped above the workspace rules.
    blocks = list(BLOCK_RE.finditer(text))
    if blocks:
        end = blocks[-1].end()
        return text[:end] + "\n" + block + text[end:]
    return text + block


def main():
    if len(sys.argv) < 2:
        sys.exit("usage: apply-monitor-layout.py '<json array>'")
    monitors = json.loads(sys.argv[1])

    for mon in monitors:
        apply_live(mon)

    try:
        with open(MONITORS_LUA) as f:
            text = f.read()
    except FileNotFoundError:
        text = HEADER
    except OSError as e:
        sys.exit("could not read %s: %s" % (MONITORS_LUA, e))

    for mon in monitors:
        text = persist(text, mon)

    tmp = MONITORS_LUA + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    os.replace(tmp, MONITORS_LUA)


if __name__ == "__main__":
    main()
