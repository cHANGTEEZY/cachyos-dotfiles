#!/usr/bin/env python3
"""Stream the pointer position from Hyprland as "x y" lines.

Layer surfaces that let all input through (effects/EdgeLight) never get
pointer events, so they follow the cursor through this instead. Polls
Hyprland's request socket about 30 times a second and prints only when the
position changes, so a still cursor costs nothing downstream.
"""

import json
import os
import socket
import sys
import time

INTERVAL = 1 / 30


def socket_path():
    base = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    return os.path.join(base, "hypr", os.environ["HYPRLAND_INSTANCE_SIGNATURE"], ".socket.sock")


def cursor(path):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(0.5)
        s.connect(path)
        s.sendall(b"j/cursorpos")
        data = b""
        while chunk := s.recv(256):
            data += chunk
    pos = json.loads(data)
    return int(pos["x"]), int(pos["y"])


def main():
    path = socket_path()
    last = None
    while True:
        try:
            pos = cursor(path)
            if pos != last:
                print(*pos, flush=True)
                last = pos
        except (OSError, ValueError, KeyError):
            time.sleep(1)  # Hyprland restarting or busy; try again shortly
        time.sleep(INTERVAL)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        sys.exit(0)
