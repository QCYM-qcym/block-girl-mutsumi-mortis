"""Synthetic fixtures exercise rejection paths without launching an application."""
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import check_native as native


class Acceptance(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        base = Path(temp.name)
        self.root = base / 'export'
        self.root.mkdir()
        self.sha = 'a' * 40
        self.game = base / '中文 副本' / 'Mutsumi-Win64'
        (self.game / 'licenses').mkdir(parents=True)
        self.out = base / 'evidence'
        self.data = {'Mutsumi.exe': b'fixture', 'Mutsumi.pck': b'different pack',
                     'SOURCE.json': b'{}', 'licenses/FONT-CREDITS.txt': b'credits'}
        for name, raw in self.data.items():
            (self.game / name).write_bytes(raw)
        self.launch = self.enterContext(patch.object(native, 'isolated'))

    def run_check(self):
        native.accept(self.root, self.sha, self.game, self.out)

    def test_short_or_mismatched_revision(self):
        (self.root / 'origin.json').write_text(json.dumps({'commit': 'b' * 40}))
        for self.sha in ('a' * 40, 'b' * 7):
            with self.assertRaises(ValueError):
                self.run_check()
        self.launch.assert_not_called()

    def test_reject_changes_before_launch(self):
        with patch.object(native.delivery, 'checked_payload', return_value=self.data):
            for name, original in self.data.items():
                with self.subTest(name=name), self.assertRaises(ValueError):
                    (self.game / name).write_bytes(b'changed')
                    self.run_check()
                (self.game / name).write_bytes(original)
            (self.game / 'override.cfg').touch()
            with self.assertRaises(ValueError):
                self.run_check()
        self.launch.assert_not_called()
        self.assertFalse(self.out.exists())

    def test_protected_or_existing_destination(self):
        with patch.object(native.delivery, 'checked_payload', return_value=self.data):
            for self.out in (self.game / 'new', self.root / 'new', self.game.parent):
                with self.assertRaises(ValueError):
                    self.run_check()
        self.launch.assert_not_called()

    def test_missing_device_and_unexpected_warnings(self):
        original = os.environ.get('APPDATA')
        menu = 'Loading resource: res://game/shell/game_feel_shell.tscn\n'
        device = 'Forward+ - Using Device #0\n'

        def simulate(args, cwd, timeout):
            self.assertNotEqual(cwd, self.game)
            folder = Path(os.environ['APPDATA'])
            self.assertEqual(folder.parent, self.out)
            log = folder / ('MV31Trial_' + self.sha[:12]) / 'logs'
            log.mkdir(parents=True)
            (log / 'godot.log').write_text(text)
            return 0

        self.launch.side_effect = simulate
        with patch.object(native.delivery, 'checked_payload', return_value=self.data):
            for index, text in enumerate([menu, device, menu + device + 'WARNING: unexpected',
                                          menu + device + 'SCRIPT ERROR: failed']):
                self.out = self.root.parent / str(index)
                with self.assertRaises(ValueError):
                    self.run_check()
                self.assertEqual(os.environ.get('APPDATA'), original)
                self.assertEqual(json.loads((self.out / 'result.json').read_text())['status'], 'FAIL')
