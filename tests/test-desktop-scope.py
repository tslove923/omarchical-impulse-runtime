#!/usr/bin/env python3
"""Regression: remote logind scopes must not own desktop network controls."""
import os
from pathlib import Path
import runpy
import unittest

launcher = runpy.run_path(str(Path(__file__).resolve().parent.parent / "bin/ii-control-center"))
scope = launcher["desktop_scope_command"]


class DesktopScopeTests(unittest.TestCase):
    bus = {"DBUS_SESSION_BUS_ADDRESS": f"unix:path=/run/user/{os.getuid()}/bus"}

    def test_ssh_session_moves_into_user_manager(self):
        command = scope("0::/user.slice/user-1000.slice/session-85.scope\n", self.bus)
        self.assertEqual(command[:6], ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--"])
        self.assertEqual(command[-1], "serve")

    def test_desktop_scope_does_not_recurse(self):
        self.assertIsNone(scope("0::/user.slice/user-1000.slice/user@1000.service/app.slice/run-r123.scope\n", self.bus))

    def test_isolated_bus_stays_isolated(self):
        self.assertIsNone(scope("0::/user.slice/user-1000.slice/session-85.scope\n", {"DBUS_SESSION_BUS_ADDRESS": "unix:path=/tmp/private-bus"}))


if __name__ == "__main__":
    unittest.main(verbosity=2)
