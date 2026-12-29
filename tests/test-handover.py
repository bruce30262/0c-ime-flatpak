"""Exercise one-shot engine replacement without touching the user's session."""
import io
import json
from pathlib import Path
import runpy
import struct
import subprocess
import unittest
from unittest.mock import Mock, patch

module = runpy.run_path(str(Path(__file__).resolve().parents[1] / 'flatpak/0c-handover'))
handover = module['handover']
read_reply = module['read_reply']
old = dict(version='1', composing='0')
current = dict(version='2', composing='0')


def frame(reply):
    data = json.dumps(reply).encode()
    return struct.pack('<I', len(data)) + data


class ReplyTests(unittest.TestCase):
    def test_health_and_drain(self):
        data = frame(dict(ok=True, info=current))
        for op in ('health', 'drain'):
            self.assertEqual(read_reply(io.BytesIO(data), op), current)
        self.assertIsNone(read_reply(io.BytesIO(), 'drain'))

    def test_reject_incomplete_frames(self):
        data = frame(dict(ok=True, info=current))
        # Even a valid JSON body must fill the declared frame.
        truncated = struct.pack('<I', len(data)) + data[4:]
        for op in ('health', 'drain'):
            for raw in (data[:3], truncated, struct.pack('<I', (1 << 20) + 1)):
                with self.subTest(op=op, raw=raw), self.assertRaises(ValueError):
                    read_reply(io.BytesIO(raw), op)
        with self.assertRaises(ValueError):
            read_reply(io.BytesIO(), 'health')

    def test_reject_invalid_health(self):
        for reply in ([], dict(ok=False), dict(ok=True, info=7), dict(ok=True, info={})):
            with self.subTest(reply=reply), self.assertRaises(ValueError):
                read_reply(io.BytesIO(frame(reply)), 'health')


class HandoverTests(unittest.TestCase):
    def setUp(self):
        self.engine = Mock()
        self.spawn = Mock()
        self.check = Mock()
        self.marker = io.StringIO()
        mocks = patch.dict(handover.__globals__, engine=self.engine, time=Mock(), os=Mock(),
                           identity=lambda _, deployment: deployment + ' 12 345',
                           subprocess=Mock(Popen=self.spawn, run=self.check))
        mocks.start()
        self.addCleanup(mocks.stop)

    def run_update(self, activate=False):
        self.marker.seek(0)
        handover('socket', self.marker, 'revision', '2', activate)

    def test_startup_preserves_lazy_launch(self):
        self.engine.return_value = None
        self.run_update()
        self.check.assert_not_called()
        self.spawn.assert_not_called()

    def test_wait_for_socket_release_verify_and_skip_repeated_activation(self):
        self.engine.side_effect = [old, old, None, True, None, None, current, current]
        self.run_update()
        self.run_update(activate=True)
        self.assertEqual([c.args for c in self.engine.call_args_list],
                         [('socket',)] * 2 + [('socket', 'drain')] +
                         [('socket', 'probe')] * 2 + [('socket',)] * 3)
        self.assertEqual(self.marker.getvalue(), 'revision 12 345')
        self.check.assert_called_once()
        self.spawn.assert_called_once()

    def test_same_upstream_version_different_package(self):
        self.marker = io.StringIO('previous 12 345')
        self.engine.side_effect = [current, current, None, None, current]
        self.run_update()
        self.spawn.assert_called_once()

    def test_reinstall_same_package_with_another_live_socket(self):
        self.marker = io.StringIO('revision 99 678')
        self.engine.side_effect = [current, current, None, None, current]
        self.run_update()
        self.spawn.assert_called_once()

    def test_manual_activation_starts_missing_engine(self):
        self.engine.side_effect = [None, None, current]
        self.run_update(activate=True)
        self.spawn.assert_called_once()
        self.assertEqual(self.marker.getvalue(), 'revision 12 345')

    def test_no_drain_if_user_resumes_composition(self):
        self.engine.side_effect = [old, dict(version='1', composing='1')]
        with self.assertRaises(RuntimeError):
            self.run_update()
        self.assertTrue(all(c.args == ('socket',) for c in self.engine.call_args_list))
        self.spawn.assert_not_called()

    def test_invalid_data_preserves_old_engine(self):
        self.check.side_effect = subprocess.CalledProcessError(1, 'check-data')
        self.engine.return_value = old
        with self.assertRaises(subprocess.CalledProcessError):
            self.run_update()
        self.engine.assert_called_once_with('socket')
        self.spawn.assert_not_called()

    def test_no_second_writer_on_timeout(self):
        self.engine.return_value = old
        with self.assertRaises(RuntimeError):
            self.run_update()
        self.spawn.assert_not_called()

    def test_no_success_marker_for_wrong_engine(self):
        self.engine.side_effect = [old, old, None, None] + [old] * 60
        with self.assertRaises(RuntimeError):
            self.run_update()
        self.assertEqual(self.marker.getvalue(), '')


if __name__ == '__main__':
    unittest.main()
