#!/usr/bin/env python3
"""Check non-destructive first-run profile/todo migration and test isolation."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

LAUNCHER = Path(__file__).resolve().parent.parent / "bin/ii-control-center"


class ProfileTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="ii profile test ")
        self.home = Path(self.temp.name)
        self.env = {key: value for key, value in os.environ.items() if not key.startswith(("XDG_", "II_NATIVE_"))}
        self.env["HOME"] = str(self.home)
        self.old = self.home / ".local/state/omarchy/trevor.ii-control-center/todo.json"
        self.base = self.home / ".local/state/omarchy/ii-native"
        self.todo = self.base / "state/quickshell/user/todo.json"
        self.tasks = [{"content": "Preserve task", "done": False}, {"content": "Completed", "done": True}]
        self.old.parent.mkdir(parents=True)
        self.old.write_text(json.dumps(self.tasks))

    def tearDown(self):
        self.temp.cleanup()

    def prepare(self):
        return subprocess.run([sys.executable, str(LAUNCHER), "prepare"], env=self.env, capture_output=True, text=True)

    def test_migrates_once_and_never_changes_previous_or_new_tasks(self):
        original = self.old.read_bytes()
        result = self.prepare()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(self.todo.read_text()), self.tasks)
        self.assertEqual(self.old.read_bytes(), original)
        changed = [{"content": "New plugin task", "done": False}]
        self.todo.write_text(json.dumps(changed))
        self.assertEqual(self.prepare().returncode, 0)
        self.assertEqual(json.loads(self.todo.read_text()), changed)
        self.assertEqual(self.old.read_bytes(), original)

    def test_explicit_profile_does_not_copy_personal_todos(self):
        self.env["II_NATIVE_HOME"] = str(self.home / "isolated")
        self.assertEqual(self.prepare().returncode, 0)
        isolated = self.home / "isolated/state/quickshell/user/todo.json"
        self.assertEqual(json.loads(isolated.read_text()), [])
        self.assertFalse(self.todo.exists())

    def test_invalid_previous_todos_fail_without_modifying_data(self):
        self.old.write_text('{"not": "a task list"}')
        original = self.old.read_bytes()
        result = self.prepare()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("unsupported format", result.stderr)
        self.assertEqual(self.old.read_bytes(), original)
        self.assertFalse(self.todo.exists())

    def test_existing_foreign_runtime_link_is_not_replaced(self):
        link = self.base / "config/quickshell/ii"
        link.parent.mkdir(parents=True)
        link.symlink_to(self.home)
        result = self.prepare()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(link.resolve(), self.home)


if __name__ == "__main__":
    unittest.main(verbosity=2)
