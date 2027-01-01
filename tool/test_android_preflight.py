"""Exercise the Windows preflight CLI without installed SDKs."""

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().with_name("android_preflight.py")


class AndroidPreflightTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="Android tools ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.flutter = self.root / "flutter/bin"
        self.env = {"PATH": str(self.flutter)}
        if "SystemRoot" in os.environ:
            self.env["SystemRoot"] = os.environ["SystemRoot"]
        self.flutter.mkdir(parents=True)
        (self.flutter / "flutter.bat").touch()
        self.cache = self.flutter / "cache/flutter.version.json"
        self.cache.parent.mkdir()
        self.cache.write_text('{"frameworkVersion":"3.50.3"}', encoding="utf-8")

        self.env["JAVA_HOME"] = str(self.root / "jdk")
        self.env["ANDROID_HOME"] = str(self.root / "sdk")
        self.release = self.root / "jdk/release"
        self.markers = (
            "jdk/bin/java.exe", "jdk/bin/javac.exe",
            "sdk/platform-tools/adb.exe",
            "sdk/platforms/android-35/android.jar",
            "sdk/platforms/android-36/android.jar",
            "sdk/build-tools/36.0.0/aapt2.exe",
            "sdk/ndk/28.2.13676358/ndk-build.cmd",
            "sdk/cmake/3.22.1/bin/cmake.exe",
        )
        for name in self.markers:
            marker = self.root / name
            marker.parent.mkdir(parents=True, exist_ok=True)
            marker.touch()
        self.release.write_text('JAVA_VERSION="21.0.13.1"\n', encoding="utf-8")

    def test_complete_tree_with_spaces(self):
        self.assertIn("markers", self.check_cli())

    def test_each_marker_required(self):
        for name in self.markers:
            with self.subTest(name=name):
                marker = self.root / name
                marker.unlink()
                self.check_cli(name.split("/", 1)[1])
                marker.touch()

    def test_multiple_gaps_in_one_report(self):
        (self.flutter / "flutter.bat").unlink()
        self.release.unlink()
        (self.root / "sdk/platforms/android-36/android.jar").unlink()
        self.check_cli("flutter.bat", "JAVA_HOME/release", "android-36")

    def test_unset_and_blank_roots(self):
        for key in ("JAVA_HOME", "ANDROID_HOME"):
            del self.env[key]
        self.check_cli("Set JAVA_HOME", "Set ANDROID_HOME")
        self.env.update(JAVA_HOME="", ANDROID_HOME="   ")
        self.check_cli("Set JAVA_HOME", "Set ANDROID_HOME")

    def test_invalid_java_metadata(self):
        for value in ("17.0.1", "210", "21.bad", ""):
            with self.subTest(value=value):
                self.release.write_text(f'JAVA_VERSION="{value}"', encoding="utf-8")
                self.check_cli("JAVA_HOME/release", "21")

    def check_cli(self, *missing):
        result = subprocess.run(
            [sys.executable, "-I", "-B", str(SCRIPT)], cwd=self.root, env=self.env,
            capture_output=True, text=True, timeout=10,
        )
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode, 2 if missing else 0, output)
        for component in missing:
            self.assertIn(component, output)
        return output

    def test_missing_flutter_ignores_empty_path_entry_and_cwd(self):
        (self.root / "flutter.bat").touch()
        self.env["PATH"] = os.pathsep + str(self.root / "empty")
        self.check_cli("flutter.bat", "PATH")

    def test_first_flutter_controls_cached_version(self):
        (self.root / "flutter.bat").touch()
        self.env["PATH"] = str(self.root) + os.pathsep + str(self.flutter)
        self.check_cli("flutter.version.json", "3.50.3")

    def test_invalid_flutter_metadata(self):
        for data in ('{"frameworkVersion":"3.50.2"}', '[]', '{'):
            with self.subTest(data=data):
                self.cache.write_text(data, encoding="utf-8")
                self.check_cli("flutter.version.json", "3.50.3")
