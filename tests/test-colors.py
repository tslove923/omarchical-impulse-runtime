#!/usr/bin/env python3
"""Exercise the actual pinned ii generator, never a mock or system theme.

Run with ILLOGICAL_IMPULSE_VIRTUAL_ENV pointing at the installed private venv.
Without its pinned dependencies these tests explicitly skip.
"""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
VENV = Path(os.environ.get(
    "ILLOGICAL_IMPULSE_VIRTUAL_ENV",
    str(Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
        / "omarchy-ii-native-control-center/venv"),
))


class RealUpstreamColors(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        interpreter = VENV / "bin/python"
        if not interpreter.is_file():
            raise unittest.SkipTest(
                "Real generator tests need the private venv; run setup-dependencies "
                "or set ILLOGICAL_IMPULSE_VIRTUAL_ENV (no dependencies installed by tests).")
        result = subprocess.run([
            str(interpreter), "-c",
            "import PIL, materialyoucolor; from importlib.metadata import version; "
            "assert version('pillow') == '11.1.0'; "
            "assert version('materialyoucolor') == '2.0.10'",
        ], capture_output=True, text=True)
        if result.returncode:
            raise unittest.SkipTest(
                "The supplied venv lacks exact upstream Pillow/materialyoucolor pins: "
                + result.stderr.strip())

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="ii-native-colors-test-")
        self.addCleanup(self.temporary.cleanup)
        self.profile = Path(self.temporary.name)
        self.config = self.profile / "config/illogical-impulse/config.json"
        self.config.parent.mkdir(parents=True)
        self.output = self.profile / "state/quickshell/user/generated/colors.json"
        self.environment = {
            **os.environ,
            "XDG_CONFIG_HOME": str(self.profile / "config"),
            "XDG_STATE_HOME": str(self.profile / "state"),
            "XDG_CACHE_HOME": str(self.profile / "cache"),
            "ILLOGICAL_IMPULSE_VIRTUAL_ENV": str(VENV),
        }
        self.settings = {"appearance": {"palette": {
            "accentColor": "#4285f4", "type": "scheme-vibrant",
        }}}
        self.write_settings()

    def write_settings(self):
        self.config.write_text(json.dumps(self.settings))

    def generate(self, *arguments):
        result = subprocess.run(
            [str(ROOT / "bin/shell-colors"), *arguments],
            env=self.environment, capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        colors = json.loads(self.output.read_text())
        self.assertGreater(len(colors), 40)
        for required in ("background", "primary", "onPrimary", "surfaceContainer"):
            self.assertRegex(colors[required], r"^#[0-9a-fA-F]{6}$")
        self.assertEqual(list(self.output.parent.glob(".colors-*")), [])
        # The adapter must not invoke app/terminal theme generation.
        self.assertFalse((self.profile / "config/matugen").exists())
        self.assertEqual(list(self.output.parent.iterdir()), [self.output])
        return colors

    @staticmethod
    def mode(colors):
        color = colors["background"]
        channels = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        # Same HSL lightness threshold used by upstream MaterialThemeLoader.
        return "dark" if (max(channels) + min(channels)) / 2 < .5 else "light"

    def test_dark(self):
        self.assertEqual(self.mode(self.generate("--mode", "dark", "--noswitch")), "dark")

    def test_light_and_no_mode_preserve_light(self):
        light = self.generate("--mode", "light", "--noswitch")
        self.assertEqual(self.mode(light), "light")
        preserved = self.generate("--noswitch")
        self.assertEqual(self.mode(preserved), "light")
        self.assertEqual(preserved, light)

    def test_palette_accent_and_scheme_are_honored(self):
        blue = self.generate("--mode", "dark")
        self.settings["appearance"]["palette"]["accentColor"] = "#ff3300"
        self.write_settings()
        orange = self.generate("--mode", "dark")
        self.assertNotEqual(blue["primary"], orange["primary"])
        self.settings["appearance"]["palette"]["type"] = "scheme-monochrome"
        self.write_settings()
        monochrome = self.generate("--mode", "dark")
        self.assertNotEqual(orange["primary"], monochrome["primary"])

    def test_invalid_mode_does_not_replace_colors(self):
        self.generate("--mode", "light")
        original = self.output.read_bytes()
        for arguments in (("--mode", "invalid"), ("--mode",)):
            with self.subTest(arguments=arguments):
                result = subprocess.run(
                    [str(ROOT / "bin/shell-colors"), *arguments],
                    env=self.environment, capture_output=True, text=True, timeout=30,
                )
                self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
                self.assertIn("--mode", result.stderr)
                self.assertEqual(self.output.read_bytes(), original)


if __name__ == "__main__":
    unittest.main(verbosity=2)
