#!/usr/bin/env python3
"""Talks to a HomePod for services/HomePod.qml.

    homepod.py find
        Prints the first HomePod on the network as JSON, or nothing.

    homepod.py run --id ID [--address IP]
        Stays connected. Prints one JSON object per line whenever something
        changes, and reads commands from stdin, one JSON object per line:
        {"do": "volume", "value": 30}, {"do": "toggle"}, {"do": "next"},
        {"do": "previous"}, {"do": "seek", "value": 90},
        {"do": "shuffle", "value": true},
        {"do": "repeat", "value": "off" | "track" | "all"}.
        Ends when stdin closes.

`run` needs pyatv, which scripts/setup-airplay.sh installs in its own
environment; `find` needs only avahi. Sound does not go through here: that is
pw-airplay's job.
"""

import argparse
import asyncio
import json
import os
import re
import socket
import subprocess
import sys
from pathlib import Path

RETRY_SECONDS = 5


def unescape(text):
    """avahi-browse writes special characters as \\DDD, one per UTF-8 byte."""
    raw = re.sub(rb"\\(\d{3})", lambda m: bytes([int(m[1])]), text.encode())
    return re.sub(rb"\\(.)", rb"\1", raw).decode(errors="replace")


def parse_browse(output):
    """HomePods in the output of `avahi-browse -rpt _airplay._tcp`."""
    found = {}
    for line in output.splitlines():
        parts = line.split(";", 9)
        if len(parts) < 10 or parts[0] != "=" or parts[2] != "IPv4":
            continue
        txt = dict(re.findall(r'"(\w+)=([^"]*)"', parts[9]))
        if not txt.get("model", "").startswith("AudioAccessory") or "deviceid" not in txt:
            continue
        # pw-airplay names its sinks after the same id, written in decimal.
        ident = str(int(txt["deviceid"].replace(":", ""), 16))
        found[ident] = {"id": ident, "name": unescape(parts[3]), "address": parts[7]}
    return sorted(found.values(), key=lambda d: d["name"])


def find(ident=None):
    """The HomePod with this id, or the first one when no id is given."""
    try:
        output = subprocess.run(
            ["avahi-browse", "-rpt", "_airplay._tcp"],
            capture_output=True, text=True, timeout=10,
        ).stdout
    except (OSError, subprocess.TimeoutExpired):
        return None
    for device in parse_browse(output):
        if ident in (None, device["id"]):
            return device
    return None


def say(kind, **values):
    print(json.dumps({"type": kind, **values}, ensure_ascii=False), flush=True)


class Artwork:
    """Keeps the current cover in a file, because QML loads images by path."""

    def __init__(self):
        runtime = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
        self.folder = Path(runtime) / "quickshell-homepod"
        self.key = None
        self.path = ""

    async def update(self, atv):
        key = atv.metadata.artwork_id
        if key == self.key:
            return False
        self.key = key
        before, self.path = self.path, ""
        art = None
        if key:
            try:
                art = await asyncio.wait_for(atv.metadata.artwork(width=256), 5)
            except Exception:  # a missing cover is not worth reporting
                art = None
        # The track may have changed again while this one was loading.
        if key != self.key:
            return False
        if art and art.bytes:
            self.folder.mkdir(mode=0o700, exist_ok=True)
            self.clear()
            target = self.folder / f"{abs(hash(key)):x}"
            target.write_bytes(art.bytes)
            self.path = str(target)
        return self.path != before

    def clear(self):
        if self.folder.is_dir():
            for old in self.folder.iterdir():
                old.unlink(missing_ok=True)


class Session:
    """One connection, from connecting to losing it."""

    def __init__(self, atv):
        self.atv = atv
        self.lost = asyncio.Event()
        self.art = Artwork()
        self.playing = None
        self.tasks = set()

    # ── Called by pyatv ──────────────────────────────────────────
    def connection_lost(self, _error):
        self.lost.set()

    def connection_closed(self):
        self.lost.set()

    def playstatus_update(self, _updater, playing):
        self.playing = playing
        self.report()
        self.spawn(self.load_art())

    def playstatus_error(self, _updater, _error):
        self.lost.set()

    def volume_update(self, _old, _new):
        self.report()

    def outputdevices_update(self, _old, _new):
        pass

    # ── Reporting ────────────────────────────────────────────────
    def spawn(self, work):
        task = asyncio.ensure_future(work)
        self.tasks.add(task)
        task.add_done_callback(self.tasks.discard)

    async def load_art(self):
        if await self.art.update(self.atv):
            self.report()

    def report(self):
        from pyatv.const import DeviceState, FeatureName, FeatureState, RepeatState, ShuffleState

        def can(name):
            return self.atv.features.in_state(FeatureState.Available, name)

        now = self.playing
        app = None
        try:
            app = self.atv.metadata.app
        except Exception:
            pass
        source = app.name if app and app.name else ""
        state = now.device_state if now else DeviceState.Idle
        say(
            "state",
            volume=round(self.atv.audio.volume) if can(FeatureName.Volume) else -1,
            playing=state in (DeviceState.Playing, DeviceState.Loading, DeviceState.Seeking),
            active=state not in (DeviceState.Idle, DeviceState.Stopped),
            title=(now and now.title) or "",
            artist=(now and now.artist) or "",
            album=(now and now.album) or "",
            source=source,
            # What this computer sends shows up under its own host name.
            here=source != "" and source == socket.gethostname(),
            position=(now and now.position) or 0,
            length=(now and now.total_time) or 0,
            shuffle=bool(now and now.shuffle not in (None, ShuffleState.Off)),
            repeat={RepeatState.Track: "track", RepeatState.All: "all"}.get(now and now.repeat, "off"),
            art=self.art.path,
            canToggle=can(FeatureName.PlayPause) or can(FeatureName.Play) or can(FeatureName.Pause),
            canNext=can(FeatureName.Next),
            canPrevious=can(FeatureName.Previous),
            canSeek=can(FeatureName.SetPosition),
            canShuffle=can(FeatureName.SetShuffle),
            canRepeat=can(FeatureName.SetRepeat),
        )

    # ── Commands ─────────────────────────────────────────────────
    async def do(self, command):
        from pyatv.const import RepeatState, ShuffleState

        remote, name, value = self.atv.remote_control, command.get("do"), command.get("value")
        if name == "volume":
            await self.atv.audio.set_volume(max(0.0, min(100.0, float(value))))
        elif name == "toggle":
            await remote.play_pause()
        elif name == "next":
            await remote.next()
        elif name == "previous":
            await remote.previous()
        elif name == "seek":
            await remote.set_position(max(0, int(value)))
        elif name == "shuffle":
            await remote.set_shuffle(ShuffleState.Songs if value else ShuffleState.Off)
        elif name == "repeat":
            await remote.set_repeat(
                {"track": RepeatState.Track, "all": RepeatState.All}.get(value, RepeatState.Off))


async def read_commands(queue):
    """Fills the queue from stdin, and ends when stdin does."""
    loop = asyncio.get_running_loop()
    reader = asyncio.StreamReader()
    await loop.connect_read_pipe(lambda: asyncio.StreamReaderProtocol(reader), sys.stdin)
    while line := await reader.readline():
        try:
            command = json.loads(line)
        except ValueError:
            continue
        if isinstance(command, dict):
            queue.put_nowait(command)


def merge(commands):
    """Of several volume steps waiting in a row, only the last one matters."""
    kept = []
    for command in commands:
        if kept and command.get("do") == "volume" == kept[-1].get("do"):
            kept.pop()
        kept.append(command)
    return kept


async def serve(session, queue):
    while True:
        waiting = [await queue.get()]
        while not queue.empty():
            waiting.append(queue.get_nowait())
        for command in merge(waiting):
            try:
                await asyncio.wait_for(session.do(command), 5)
            except Exception as error:
                say("failed", command=command.get("do"), reason=str(error) or type(error).__name__)


async def connect_once(ident, address, queue):
    """Connects and serves until the connection is lost. Returns the address
    to try next, or None to look the HomePod up again."""
    import pyatv

    loop = asyncio.get_running_loop()
    if not address:
        device = await asyncio.to_thread(find, ident)
        if not device:
            say("offline")
            return None
        say("device", device=device)
        address = device["address"]

    found = await pyatv.scan(loop, hosts=[address], timeout=4)
    # Another device may have been given the address since.
    found = [c for c in found if any(
        i.replace(":", "").lower() == f"{int(ident):012x}" for i in c.all_identifiers)]
    if not found:
        say("offline")
        return None

    info = found[0].device_info
    atv = await pyatv.connect(found[0], loop)
    session = Session(atv)
    worker = None
    try:
        atv.listener = session
        atv.audio.listener = session
        atv.push_updater.listener = session
        atv.push_updater.start()
        # Commands left over from before belong to an earlier state.
        while not queue.empty():
            queue.get_nowait()
        say("connected", name=found[0].name, model=info.model_str, version=info.version or "")
        session.report()
        worker = asyncio.ensure_future(serve(session, queue))
        await session.lost.wait()
        say("offline")
        return address
    finally:
        if worker:
            worker.cancel()
        for task in list(session.tasks):
            task.cancel()
        session.art.clear()
        await asyncio.gather(*atv.close(), return_exceptions=True)


async def stay_connected(ident, address, queue):
    while True:
        try:
            address = await connect_once(ident, address, queue)
        except Exception as error:
            say("offline", reason=str(error) or type(error).__name__)
            address = None
        await asyncio.sleep(RETRY_SECONDS)


async def run(ident, address):
    queue = asyncio.Queue()
    link = asyncio.ensure_future(stay_connected(ident, address, queue))
    await read_commands(queue)
    link.cancel()
    await asyncio.gather(link, return_exceptions=True)


def main():
    parser = argparse.ArgumentParser(description="HomePod control for the desktop shell.")
    modes = parser.add_subparsers(dest="mode", required=True)
    modes.add_parser("find")
    runner = modes.add_parser("run")
    runner.add_argument("--id", required=True)
    runner.add_argument("--address", default="")
    args = parser.parse_args()

    if args.mode == "find":
        device = find()
        if device:
            print(json.dumps(device, ensure_ascii=False))
        return
    try:
        asyncio.run(run(args.id, args.address))
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
