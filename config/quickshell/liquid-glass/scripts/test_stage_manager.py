"""Run with python3 -m unittest discover -s scripts -p test_stage_manager.py."""
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch

import stage_manager as stage


def window(address, app, workspace, rank=0, **options):
    return {'address': address, 'class': app, 'workspace': {'name': workspace},
            'focusHistoryID': rank, **options}


class StageTest(unittest.TestCase):
    def setUp(self):
        self.editor = window('0xa', 'Editor', '2')
        self.browser = window('0xb', 'Browser', stage.PARK, 1)
        self.homes = {'0xb': '2'}

    def test_open_keeps_active_and_groups_related_windows(self):
        clients = [window('0xc', 'Browser', '2', -1), self.editor,
                   window('0xb', 'Browser', '2', 2), window('0xd', 'Editor', '2', 3)]
        _, commands, cards, _ = stage.plan(clients, '2', {}, True)
        self.assertEqual(commands, [stage.move(a, stage.PARK) for a in ['0xb', '0xc']])
        self.assertEqual(cards, [dict(app='Browser', count=2, address='0xb')])

    def test_switch_restores_then_focuses_before_parking(self):
        clients = [self.editor, self.browser]
        _, commands, cards, _ = stage.plan(clients, '2', self.homes, True, '0xb')
        self.assertEqual(commands[0], stage.move('0xb', '2'))
        self.assertIn('hl.dsp.focus', commands[1])
        self.assertEqual(commands[2], stage.move('0xa', stage.PARK))
        self.assertEqual(cards[0]['address'], '0xa')

    def test_cursor_warp_guard_covers_switch_and_restores_on_error(self):
        _, commands, _, _ = stage.plan([self.editor, self.browser], '2', self.homes, True, '0xb')
        with patch.object(stage, 'hypr', return_value='ok') as hypr:
            stage.apply_stage(commands)
        action, lua = hypr.call_args.args
        self.assertEqual(action, 'eval')
        harness = """
local setting, fail, calls
hl = {
    get_config = function(key) assert(key == "cursor:no_warps") return setting end,
    config = function(opts) setting = opts.cursor.no_warps end,
    dsp = {window = {move = function(x) return x end}, focus = function(x) return x end},
    dispatch = function()
        assert(setting == true)
        calls = calls + 1
        if fail and calls == 2 then error("window closed") end
    end
}
local function switch()
""" + lua + """
end
for _, initial in ipairs({false, true}) do
    for _, broken in ipairs({false, true}) do
        setting, fail, calls = initial, broken, 0
        local ok = pcall(switch)
        assert(ok == (not broken))
        assert(setting == initial)
        assert(calls == (broken and 2 or 3))
    end
end
"""
        subprocess.run(['lua', '-'], input=harness, text=True, check=True)

    def test_moving_last_visible_window_does_not_strand_parked_app(self):
        self.editor['workspace']['name'] = '3'
        homes, commands, cards, _ = stage.plan([self.editor, self.browser], '3',
                                                {'0xa': '2', **self.homes}, True)
        self.assertEqual(homes['0xa'], '3')
        self.assertEqual(commands, [stage.move('0xb', '2')])
        self.assertFalse(cards)

    def test_unrelated_workspaces_and_pinned_windows(self):
        clients = [self.editor, self.browser, window('0xc', 'Other', '4'),
                   window('0xd', 'Float', '2', pinned=True), window('0xe', 'Term', 'special:other')]
        _, commands, _, dock = stage.plan(clients, '2', self.homes, True)
        self.assertFalse(commands)
        self.assertEqual(len(dock), 3)
        _, commands, _, _ = stage.plan(clients, '4', self.homes, True, '0xb')
        self.assertEqual(commands[0], stage.move('0xb', '2'))
        self.assertFalse(any('0xc' in cmd for cmd in commands))

    def test_disabled_restores_and_purges_closed_addresses(self):
        homes, commands, cards, _ = stage.plan([self.browser], '3', self.homes, False)
        self.assertEqual(commands, [stage.move('0xb', '2')])
        self.assertFalse(homes or cards)
        self.assertEqual(stage.plan([], '2', self.homes, True)[0], {})

    def test_no_phantom_highlights(self):
        clients = [self.browser, window('0xc', 'Closed', '2', mapped=False),
                   window('0xd', 'Hidden', '3', hidden=True), window('0xe', stage.SAVER, '1')]
        self.assertEqual(stage.occupancy(clients), [])
        self.assertEqual(stage.occupancy(clients + [self.editor]), ['2'])

    @patch.object(stage.subprocess, 'Popen')
    def test_capture_crash_falls_back_once(self, spawn):
        with tempfile.TemporaryDirectory() as tmp:
            rail = stage.Renderer(tmp)
            data = dict(cards=[{'address': '0xb'}])
            spawn.return_value = Mock()
            spawn.return_value.poll.return_value = -11
            rail.update(data)
            self.assertEqual(spawn.call_args.kwargs['env']['STAGE_ICONS'], '0')
            rail.update(data)
            self.assertEqual(spawn.call_args.kwargs['env']['STAGE_ICONS'], '1')
            with self.assertRaises(RuntimeError):
                rail.update(data)

    def test_highlight_uses_post_move_snapshot(self):
        monitor = {'name': 'DP-1', 'activeWorkspace': {'name': '2'}}
        before = [self.editor, window('0xb', 'Browser', '2', 1)]
        with tempfile.TemporaryDirectory() as tmp, patch.object(stage, 'STORE', Path(tmp)/'store'), \
                patch.object(stage, 'snapshot', side_effect=[(before, monitor), ([self.browser], monitor)]), \
                patch.object(stage, 'hypr', return_value='ok'):
            self.assertEqual(stage.sync(True, '', False, Mock())['occupied'], [])
