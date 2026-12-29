#!/usr/bin/env python3
"""Extract keybindings from hypr/keybinds.lua as JSON.

The bindings are Lua calls, not config lines, so there is nothing to query at
runtime — `hyprctl binds` reports the dispatchers but not the human-readable
intent, and the Lua file is the only place the two sit together. This does a
shallow textual parse rather than evaluating Lua: it reads the key expression
and the dispatcher, resolves the handful of local variables the file defines
for program names, and gives up gracefully on anything it does not recognise.

Output: [{"action": str, "keys": [str, ...]}, ...]
"""

import json
import os
import re
import sys

# `hl.bind(<keys>, hl.dsp.<dispatcher>(<args>))`, possibly wrapped across
# lines and optionally assigned to a local.
BIND_RE = re.compile(
    r"hl\.bind\(\s*(?P<keys>.+?)\s*,\s*hl\.dsp\.(?P<disp>[\w.]+)\((?P<args>.*?)\)\s*\)",
    re.S,
)
LOCAL_RE = re.compile(r'^\s*local\s+(\w+)\s*=\s*"([^"]*)"', re.M)

# Dispatcher name -> human phrasing. Anything unlisted falls back to the
# dispatcher itself, which is still more informative than dropping the bind.
ACTIONS = {
    "window.close": "Close window",
    "window.float": "Toggle floating",
    "window.fullscreen": "Toggle fullscreen",
    "window.pseudo": "Toggle pseudo-tile",
    "window.split": "Toggle split direction",
    "window.drag": "Drag window",
    "window.resize": "Resize window",
    "layout": "Toggle split direction",
    "workspace.toggle_special": "Toggle scratchpad",
    "exit": "Exit Hyprland",
}

# `hl.dsp.focus` and `hl.dsp.window.move` mean different things depending on
# whether they are given a direction or a workspace number, so they are
# resolved from their arguments rather than from the name alone.
def directional(disp, args):
    if disp == "focus":
        if "workspace" in args:
            return "Switch workspace"
        return "Move focus"
    if disp == "window.move":
        if "workspace" in args:
            return "Move window to workspace"
        return "Move window"
    return None


# Recognisable programs inside long shell one-liners.
PROGRAM_HINTS = [
    ("ipc call clipboard", "Clipboard history"),
    ("ipc call stagemanager alttab", "Cycle windows"),
    ("ipc call stagemanager", "Stage Manager"),
    ("ipc call themes", "Theme switcher"),
    ("grim", "Screenshot to clipboard"),
    ("slurp", "Screenshot to clipboard"),
    ("hyprlock", "Lock screen"),
    ("lock.sh", "Lock screen"),
    ("record_window.sh", "Record a screen region"),
    ("record_screen.sh", "Record the screen"),
    ("wpctl", "Adjust volume"),
    ("brightnessctl", "Adjust brightness"),
    ("playerctl", "Media control"),
]


def clean_keys(expr, locals_map):
    """Turn a Lua key expression into a list of key chips."""
    expr = expr.replace("mainMod", "SUPER")
    parts = [p.strip() for p in expr.split("..")]
    out = []
    for part in parts:
        part = part.strip()
        if part.startswith('"') and part.endswith('"'):
            part = part[1:-1]
        part = locals_map.get(part, part)
        for token in part.split("+"):
            token = token.strip()
            if token:
                out.append(token)
    return out


def describe(disp, args, locals_map):
    directed = directional(disp, args)
    if directed:
        return directed

    if disp == "exec_cmd":
        cmd = args.strip()
        if cmd.startswith('"') and cmd.endswith('"'):
            cmd = cmd[1:-1]
        cmd = locals_map.get(cmd, cmd)
        # Long inline shell one-liners say nothing useful in a reference
        # table; name the program instead. Peel off the shell wrappers first,
        # otherwise every scripted bind reads as "Run sh".
        low = cmd.lower()
        for needle, label in PROGRAM_HINTS:
            if needle in low:
                return label

        tokens = cmd.strip().split()
        skip = {"sh", "bash", "-c", "command", "-v", "exec", "env"}
        first = "command"
        for tok in tokens:
            tok = tok.strip("'\"")
            if tok and tok not in skip and not tok.startswith("-"):
                first = tok
                break
        if len(cmd) > 44:
            return "Run " + first.rsplit("/", 1)[-1]
        return "Run " + cmd
    return ACTIONS.get(disp, disp.replace(".", " "))


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else (
        os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "hypr/keybinds.lua"))
    try:
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
    except OSError:
        print("[]")
        return 0

    locals_map = dict(LOCAL_RE.findall(text))

    binds = []
    seen = set()
    for m in BIND_RE.finditer(text):
        keys = clean_keys(m.group("keys"), locals_map)
        if not keys:
            continue
        # The workspace binds are generated in a `for i = 1, 10` loop, so the
        # key expression is the loop variable. Show the range instead of a
        # literal "key", which is what a naive parse yields.
        keys = ["1-0" if k == "key" else k for k in keys]
        action = describe(m.group("disp"), m.group("args"), locals_map)
        sig = (action, tuple(keys))
        if sig in seen:
            continue
        seen.add(sig)
        binds.append({"action": action, "keys": keys})

    # Alt+Tab is a Lua function so Stage Manager can reach parked windows.
    # The dispatcher regex above never sees those binds.
    if "cycleWindows" in text or "stagealttab" in text:
        for keys, action in (
            (["ALT", "Tab"], "Cycle windows"),
            (["ALT", "SHIFT", "Tab"], "Cycle windows backward"),
            (["SUPER", "Tab"], "Cycle windows"),
            (["SUPER", "SHIFT", "Tab"], "Cycle windows backward"),
        ):
            sig = (action, tuple(keys))
            if sig in seen:
                continue
            seen.add(sig)
            binds.append({"action": action, "keys": keys})

    print(json.dumps(binds))
    return 0


if __name__ == "__main__":
    sys.exit(main())
