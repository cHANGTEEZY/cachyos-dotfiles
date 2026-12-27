"""Serialize Hyprland stage changes. Only the preview process owns capture handles."""
import json
import os
from pathlib import Path
import re
import select
import signal
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
STORE = ROOT / 'stagemanager.json'
PARK = 'special:stagemanager'
SAVER = 'org.changteezy.screensaver'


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
                                  count=len(wins)))
        if choice:
            moves.append(f'hl.dispatch(hl.dsp.focus({{ window = "address:{requested}" }}))')

    for ws, candidates in groups.items():
        for k, wins in candidates.items():
            dock.append(dict(key=k, address=wins[0]['address'], local=ws == workspace))
    dock.sort(key=lambda a: not a['local'])
    return homes_now, moves + park, cards, dock


class Renderer:
    def __init__(self, directory):
        self.path = Path(directory) / 'rail.json'
        self.child = None
        self.fallback = False

    def update(self, data):
        save(self.path, data)
        if self.child is not None and self.child.poll() is not None:
            if self.fallback:
                raise RuntimeError('Stage rail exited twice')
            self.fallback = True
            self.child = None
        if data['cards'] and self.child is None:
            env = dict(os.environ, STAGE_MODEL=str(self.path), STAGE_ICONS=str(int(self.fallback)),
                       STAGE_PARENT=str(os.getpid()))
            self.child = subprocess.Popen(
                ['qs', '--allow-duplicate', '-p', str(ROOT / 'stagemanager' / 'shell.qml')],
                stdin=subprocess.DEVNULL, stdout=sys.stderr, env=env)

    def stop(self):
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


def sync(enabled, requested, reduced, renderer):
    clients, monitor = snapshot()
    workspace = monitor['activeWorkspace']['name']
    homes = json.loads(STORE.read_text()).get('homes', {}) if STORE.exists() else {}
    covered = any(c.get('class') == SAVER and c.get('mapped', True) for c in clients)
    hidden = covered or bool(monitor.get('specialWorkspace', {}).get('name'))
    if enabled and hidden:
        renderer.update(dict(cards=[], monitor=monitor['name'], reduced=reduced))
        return dict(enabled=True, occupied=occupancy(clients), apps=[])
    current, commands, cards, dock = plan(clients, workspace, homes, enabled, requested)
    # Persist destinations before parking. Retain them until restoration succeeds.
    if enabled:
        save(STORE, dict(enabled=False, homes=current))
    if commands:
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
        renderer.update(dict(monitor=monitor['name'], cards=cards, reduced=reduced))
    return dict(enabled=enabled, occupied=occupancy(clients), apps=dock)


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
            result = sync(enabled, requested, reduced, renderer)
            if result:
                print(json.dumps(result), flush=True)
            next_check = time.monotonic() + 2
    finally:
        renderer.stop()
        if enabled:
            sync(False, '', False, renderer)


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    with tempfile.TemporaryDirectory(prefix='stage-', dir=os.environ.get('XDG_RUNTIME_DIR')) as tmp:
        run(Renderer(tmp))
