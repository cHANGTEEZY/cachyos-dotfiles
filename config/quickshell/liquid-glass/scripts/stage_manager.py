"""Serialize Hyprland stage changes. Window snapshots are written beside the rail model."""
import json
import os
from pathlib import Path
import re
import select
import signal
import subprocess
import sys
import tempfile
import threading
import time
import zlib

ROOT = Path(__file__).resolve().parents[1]
STORE = ROOT / 'stagemanager.json'
PARK = 'special:stagemanager'
SAVER = 'org.changteezy.screensaver'
FLAG = Path(os.environ.get('XDG_RUNTIME_DIR') or '/tmp') / 'liquid-glass-stage'


def write_flag(enabled):
    try:
        FLAG.write_text('1\n' if enabled else '0\n')
    except OSError:
        pass


def hypr(*args):
    return subprocess.check_output(['hyprctl', *args], text=True, timeout=3).strip()


def save(path, data):
    text = json.dumps(data, separators=(',', ':'))
    if path.exists() and path.read_text() == text:
        return
    with tempfile.NamedTemporaryFile('w', dir=path.parent, delete=False) as out:
        out.write(text)
    os.replace(out.name, path)


def normal(ws):
    return bool(re.fullmatch(r'[1-9][0-9]*', ws))


def key(c):
    return re.sub('[^a-z0-9]', '', (c.get('class') or c.get('initialClass') or '').lower())


def move(addr, dest):
    return f'hl.dispatch(hl.dsp.window.move({{ window = "address:{addr}", workspace = "{dest}", follow = false }}))'


def plan(clients, workspace, homes, enabled, requested=''):
    """Plan from one snapshot. Never derive occupancy from saved homes."""
    homes_now, groups = {}, {}
    moves, park = [], []
    def rank(c):
        history = c.get('focusHistoryID', -1)
        return history if history >= 0 else 99999

    for c in sorted(clients, key=rank):
        addr = c['address']
        if not re.fullmatch(r'0x[0-9a-fA-F]+', addr) or not c.get('mapped', True):
            continue
        here = c['workspace']['name']
        home = homes.get(addr, '') if here == PARK else here
        if here == PARK and not normal(home):
            home = workspace if normal(workspace) else '1'
        if not normal(home):
            continue
        if (not enabled or c.get('pinned') or not key(c) or c.get('class') == SAVER):
            if here == PARK:
                moves.append(move(addr, home))
            continue
        homes_now[addr] = home
        groups.setdefault(home, {}).setdefault(key(c), []).append(c)

    # A dock click on another workspace must not move the app to this one.
    workspace = homes_now.get(requested, workspace)
    cards, dock = [], []
    for ws, candidates in groups.items():
        visible = [k for k, wins in candidates.items()
                   if any(c['workspace']['name'] == ws for c in wins)]
        # Leave other workspaces alone, except to recover the last parked
        # group if the user moved/closed their last visible window.
        if ws != workspace and visible:
            continue
        choice = next((k for k, wins in candidates.items()
                       if any(c['address'] == requested for c in wins)), None)
        active = choice or (visible or list(candidates))[0]
        for k, wins in candidates.items():
            for c in wins:
                addr = c['address']
                parked = c['workspace']['name'] == PARK
                if k == active and parked:
                    moves.append(move(addr, ws))
                elif ws == workspace and k != active and not parked:
                    park.append(move(addr, PARK))
            if ws == workspace and k != active:
                front = wins[0]
                cards.append(dict(address=front['address'], app=front.get('class') or front['initialClass'],
                                  count=len(wins), stableId=str(front.get('stableId') or '')))
        if choice:
            moves.append(f'hl.dispatch(hl.dsp.focus({{ window = "address:{requested}" }}))')

    for ws, candidates in groups.items():
        for k, wins in candidates.items():
            dock.append(dict(key=k, address=wins[0]['address'], local=ws == workspace))
    dock.sort(key=lambda a: not a['local'])
    return homes_now, moves + park, cards, dock


class PreviewCache:
    """Capture one frame per window at a time, with bounded parallelism."""

    def __init__(self, directory):
        self.directory = Path(directory) / 'previews'
        self.directory.mkdir(exist_ok=True)
        self.index = Path(directory) / 'previews.json'
        self.files = {}
        self.checksums = {}
        self.due = {}
        self.busy = {}
        self.changed = threading.Condition()
        self.workers = []
        self.stopping = False
        self.generation = 0
        self.idle = {}
        save(self.index, {})

    def set_cards(self, cards, keep=()):
        # Address reuse must never show a previous window's contents.
        wanted = [(card['address'], str(card.get('stableId') or '')) for card in cards]
        wanted = [key for key in wanted if re.fullmatch(r'0x[0-9a-fA-F]+', key[0])
                  and re.fullmatch(r'[0-9a-fA-F]+', key[1])]
        with self.changed:
            self.due = {key: self.due.get(key, 0) for key in wanted}
            for key in self.busy.keys() - self.due.keys():
                self.busy[key] = False  # Discard any in-flight frame after a switch.
            # Retain an already captured frame while its app is on stage.
            # Do not keep capturing it or keep frames across hidden rails.
            retain = set(wanted)
            if wanted:
                retain.update(keep)
            removed = self.files.keys() - retain
            for key in removed:
                self.checksums.pop(key, None)
                for frame in self.files.pop(key):
                    frame.unlink(missing_ok=True)
            if removed:
                self._publish()
            self.idle = {key: self.idle.get(key, 0) for key in wanted}
            # A new request can start even if the previous window is still busy.
            while wanted and len(self.workers) < min(3, len(wanted) + 1):
                worker = threading.Thread(target=self._run, name='stage-preview', daemon=True)
                self.workers.append(worker)
                worker.start()
            self.changed.notify_all()

    def stop(self):
        with self.changed:
            self.stopping = True
            self.changed.notify_all()
        for worker in self.workers:
            worker.join()
        self.workers.clear()
        self.stopping = False
        self.set_cards([])

    def _run(self):
        while True:
            with self.changed:
                while not self.stopping:
                    # New cards get a deadline of zero, ahead of refresh work.
                    key = min((k for k in self.due if k not in self.busy),
                              key=self.due.get, default=None)
                    wait = None if key is None else self.due[key] - time.monotonic()
                    if wait is not None and wait <= 0:
                        self.busy[key] = True
                        break
                    self.changed.wait(wait)
                else:
                    return
            try:
                frame = self._capture(key[1])
                checksum = zlib.crc32(frame)
            except (OSError, subprocess.SubprocessError):
                frame = None
            with self.changed:
                if not self.busy.pop(key) or self.stopping:
                    self.changed.notify_all()
                    del frame
                    continue
                try:
                    fresh = frame and self._store(key, frame, checksum)
                except OSError:
                    fresh = False
                del frame
                # Refresh changing previews quickly, back off for static apps.
                self.idle[key] = 0 if fresh else min(3, self.idle[key] + 1)
                delay = min(0.60, 0.12 * 2 ** self.idle[key])
                self.due[key] = time.monotonic() + delay

    @staticmethod
    def _capture(stable):
        # Pipe avoids polling for process exit and re-reading a temporary PNG.
        return subprocess.check_output(
            ['grim', '-t', 'png', '-l', '1', '-T', stable, '-'],
            timeout=0.8, stderr=subprocess.DEVNULL)

    def _store(self, key, frame, checksum):
        history = self.files.setdefault(key, [])
        if history and self.checksums.get(key) == checksum:
            return False
        self.generation += 1
        path = self.directory / f'{key[0][2:]}-{self.generation}.png'
        path.write_bytes(frame)
        history.append(path)
        # Publish immediately. The other cards may still be capturing.
        self._publish()
        self.checksums[key] = checksum
        for stale in history[:-3]:
            stale.unlink(missing_ok=True)
        del history[:-3]
        return True

    def _publish(self):
        save(self.index, {f'{addr}:{stable}': str(history[-1])
                          for (addr, stable), history in self.files.items() if history})


class Renderer:
    def __init__(self, directory):
        self.path = Path(directory) / 'rail.json'
        self.previews = PreviewCache(directory)
        self.child = None
        self.fallback = False

    def prepare(self, cards, clients, homes, workspace):
        keep = {(c['address'], str(c.get('stableId') or '')) for c in clients
                if homes.get(c['address']) == workspace}
        self.previews.set_cards([] if self.fallback else cards, keep)

    def update(self, data):
        if self.child is not None and self.child.poll() is not None:
            # Keep Stage Manager running if the preview strip exits. The next
            # update restarts it in icon mode instead of parking every window.
            self.fallback = True
            self.child = None
        if not data['cards'] or self.fallback:
            self.previews.set_cards([])
        save(self.path, data)
        if data['cards'] and self.child is None:
            env = dict(os.environ, STAGE_MODEL=str(self.path), STAGE_ICONS=str(int(self.fallback)),
                       STAGE_PARENT=str(os.getpid()), STAGE_PREVIEWS=str(self.previews.index))
            self.child = subprocess.Popen(
                ['qs', '--allow-duplicate', '-p', str(ROOT / 'stagemanager' / 'shell.qml')],
                stdin=subprocess.DEVNULL, stdout=sys.stderr, env=env)

    def stop(self):
        self.previews.stop()
        if self.child is not None and self.child.poll() is None:
            self.child.terminate()
            try:
                self.child.wait(1)
            except subprocess.TimeoutExpired:
                self.child.kill()
                self.child.wait()
        self.child = None
        self.fallback = False


def apply_stage(commands):
    # Keep cursor suppression inside a single compositor call. Restoring the
    # old setting here also avoids overwriting any subsequent physical motion.
    actions = '\n'.join(commands)
    lua = f"""
local previous = hl.get_config("cursor:no_warps")
if previous == nil then error("Cannot read cursor:no_warps") end
hl.config({{ cursor = {{ no_warps = true }} }})
local ok, reason = pcall(function()
{actions}
end)
hl.config({{ cursor = {{ no_warps = previous }} }})
if not ok then error(reason) end
"""
    reply = hypr('eval', lua)
    if 'error' in reply.lower():
        raise RuntimeError(reply)


def snapshot():
    clients = json.loads(hypr('clients', '-j'))
    monitor = next(m for m in json.loads(hypr('monitors', '-j')) if m['focused'])
    return clients, monitor


def occupancy(clients):
    return sorted({c['workspace']['name'] for c in clients if c.get('mapped', True)
                   and not c.get('hidden') and c.get('class') != SAVER
                   and normal(c['workspace']['name'])})


def stage_windows(clients, workspace, homes):
    """Windows Alt+Tab may reach on this Stage Manager workspace."""
    windows = []
    for c in clients:
        addr = c.get('address', '')
        if not re.fullmatch(r'0x[0-9a-fA-F]+', addr) or not c.get('mapped', True) or c.get('hidden'):
            continue
        if not key(c) or c.get('class') == SAVER:
            continue
        here = c['workspace']['name']
        home = homes.get(addr, '') if here == PARK else here
        if here == PARK and not normal(home):
            home = workspace if normal(workspace) else '1'
        if home != workspace or here not in (workspace, PARK):
            continue
        history = c.get('focusHistoryID', -1)
        windows.append(dict(address=addr, app=c.get('class') or c.get('initialClass') or '',
                            title=c.get('title') or '', history=history if history >= 0 else 99999,
                            parked=here == PARK))
    windows.sort(key=lambda w: w['history'])
    return windows


def sync(enabled, requested, reduced, renderer):
    write_flag(enabled)
    clients, monitor = snapshot()
    workspace = monitor['activeWorkspace']['name']
    homes = json.loads(STORE.read_text()).get('homes', {}) if STORE.exists() else {}
    covered = any(c.get('class') == SAVER and c.get('mapped', True) for c in clients)
    hidden = covered or bool(monitor.get('specialWorkspace', {}).get('name'))
    if enabled and hidden:
        renderer.update(dict(cards=[], monitor=monitor['name'], reduced=reduced))
        return dict(enabled=True, occupied=occupancy(clients), apps=[], homes=homes,
                    windows=stage_windows(clients, workspace, homes))
    current, commands, cards, dock = plan(clients, workspace, homes, enabled, requested)
    # Persist destinations before parking. Retain them until restoration succeeds.
    if enabled:
        save(STORE, dict(enabled=False, homes=current))
    if commands:
        if enabled and cards and not any(c.get('fullscreen') for c in clients):
            # Overlap the first frame with the move and compositor round trip.
            renderer.prepare(cards, clients, current, workspace)
        apply_stage(commands)
        clients, monitor = snapshot()
        workspace = monitor['activeWorkspace']['name']
        _, _, cards, dock = plan(clients, workspace, current, enabled)
    if not enabled:
        if not any(c['workspace']['name'] == PARK for c in clients):
            save(STORE, dict(enabled=False, homes={}))
        renderer.stop()
    else:
        if any(c.get('fullscreen') and c['workspace']['name'] == workspace for c in clients):
            cards = []
        if cards:
            renderer.prepare(cards, clients, current, workspace)
        renderer.update(dict(monitor=monitor['name'], cards=cards, reduced=reduced))
    published = current if enabled else {}
    return dict(enabled=enabled, occupied=occupancy(clients), apps=dock, homes=published,
                windows=stage_windows(clients, workspace, published) if enabled else [])


def run(renderer):
    pending = b''
    enabled = reduced = False
    next_check = 0
    try:
        while True:
            wait = max(0, next_check - time.monotonic()) if enabled else None
            requested = ''
            if select.select([0], [], [], wait)[0]:
                chunk = os.read(0, 65536)
                if not chunk:
                    break
                *lines, pending = (pending + chunk).split(b'\n')
                if not lines:
                    continue
                for line in lines:
                    msg = json.loads(line)
                    enabled, reduced = msg['enabled'], msg['reduced']
                    if not enabled or msg.get('address'):
                        requested = msg.get('address', '')
            try:
                result = sync(enabled, requested, reduced, renderer)
            except (OSError, RuntimeError, subprocess.SubprocessError, json.JSONDecodeError, KeyError, StopIteration) as exc:
                print(f'Stage Manager sync failed: {exc}', file=sys.stderr, flush=True)
                result = None
            if result:
                print(json.dumps(result), flush=True)
            next_check = time.monotonic() + 2
    finally:
        renderer.stop()
        write_flag(False)
        if enabled:
            sync(False, '', False, renderer)


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    with tempfile.TemporaryDirectory(prefix='stage-', dir=os.environ.get('XDG_RUNTIME_DIR')) as tmp:
        run(Renderer(tmp))
