from contextlib import closing
from pathlib import Path
import sqlite3
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock, patch

import ci
import desktop_e2e
import e2e_process
import play_bundle


class DesktopObserverTest(unittest.TestCase):
    def test_interrupted_writer_does_not_break_restart_observation(self):
        with TemporaryDirectory() as directory:
            path = Path(directory).resolve() / "test.sqlite"
            # Spill dirty pages, then stop the writer before commit, as on restart.
            subprocess.run([sys.executable, "-c", """
import os, sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.execute('PRAGMA journal_mode=DELETE')
db.execute('CREATE TABLE samples(serial, observed_ms, reading)')
db.execute("INSERT INTO samples VALUES ('SITE-TEST', 1, '{}')")
db.commit()
db.execute('PRAGMA cache_size=2')
db.execute("INSERT INTO samples VALUES ('SITE-TEST', 3, zeroblob(100000))")
os._exit(0)
""", str(path)], check=True)

            def commit_fresh_sample(_):
                with closing(sqlite3.connect(path)) as writer:
                    writer.execute("INSERT INTO samples VALUES ('SITE-TEST', 2, '{\"solar\":1200}')")
                    writer.commit()

            app = Mock()
            app.poll.side_effect = [None, None]
            with patch.object(desktop_e2e, 'sleep', commit_fresh_sample):
                result = desktop_e2e.wait_for_reading(app, path, 1, 'restart')
            self.assertEqual(result, (2, {'solar': 1200}))


class PlayReleaseTest(unittest.TestCase):
    def test_version_code_advances_across_tracks(self):
        self.assertEqual(play_bundle.next_code(11, 0), 11)
        self.assertEqual(play_bundle.next_code(11, 11), 12)
        self.assertEqual(play_bundle.next_code(11, 230), 231)
        self.assertEqual(play_bundle.next_code(11, 2099999999), 2100000000)
        for last in (-1, 2100000000):
            with self.assertRaises(SystemExit):
                play_bundle.next_code(11, last)

    def test_upload_certificate_must_match(self):
        digest = ":".join(["AB"] * 32)
        certificate = f"Owner: CN=Release\n SHA256: {digest}"
        self.assertEqual(play_bundle.check_certificate(certificate, "ab" * 32), digest)
        for invalid, expected in [(certificate, "cd" * 32), ("", None),
                                  ("Android Debug " + certificate, None)]:
            with self.assertRaises(SystemExit):
                play_bundle.check_certificate(invalid, expected)


class RunnerTest(unittest.TestCase):
    def test_windows_cleanup_only_targets_running_child_tree_on_failure(self):
        for status in (None, 0):
            with self.subTest(status=status), patch.object(e2e_process, "os") as host, \
                    patch.object(subprocess, "Popen") as launch, patch.object(subprocess, "run") as kill:
                host.name = "nt"
                child = launch.return_value.__enter__.return_value
                child.pid = 123
                child.poll.return_value = status
                with self.assertRaisesRegex(RuntimeError, "test failed"):
                    with e2e_process.process(["simulator"]):
                        raise RuntimeError("test failed")
                if status is None:
                    kill.assert_called_once()
                    self.assertEqual(kill.call_args.args[0], ["taskkill", "/PID", "123", "/T", "/F"])
                else:
                    kill.assert_not_called()

    def test_mutation_summary_requires_exact_count_no_timeouts_and_no_survivors(self):
        with TemporaryDirectory() as directory, patch.object(ci, "ROOT", Path(directory)), \
                patch.object(ci, "run") as run, patch("builtins.print"):
            for folder in ("tool", "lib", "test", "licenses"):
                (ci.ROOT / folder).mkdir()
            for file in ("pubspec.yaml", "pubspec.lock"):
                (ci.ROOT / file).touch()
            source = ci.ROOT / "lib/local.dart"
            source.write_text("original")
            (ci.ROOT / "tool/mutation.xml").write_text(
                '<plan><files><file>lib/local.dart</file></files><rules>'
                '<literal id="sample" text="original"><mutation text="changed"/></literal>'
                '</rules></plan>')
            valid = "Total tests: 1\nTimeouts: 0\nUndetected Mutations: 0 (0.00%)"
            def simulate_tool(*args, **kwargs):
                if kwargs.get("capture"):
                    target = kwargs["cwd"] / "lib/local.dart"
                    self.assertFalse(target.samefile(source))
                    target.write_text("changed")
                    return valid

            run.side_effect = simulate_tool
            ci.mutations()
            self.assertEqual(source.read_text(), "original")
            run.side_effect = None
            for report in ("", valid.replace("tests: 1", "tests: 10"),
                           valid.replace("Timeouts: 0", "Timeouts: 1"),
                           valid.replace("0 (0.00%)", "1 (100.00%)")):
                with self.subTest(report=report), self.assertRaisesRegex(ValueError, "Expected 1 detected"):
                    run.return_value = report
                    ci.mutations()

    def test_scanner_failure_is_reported_and_remaining_audits_run(self):
        # A successful final audit must not mask a preceding CI failure.
        with (patch("sys.argv", ["ci.py", "--security"]),
              patch("builtins.print"),
              patch.object(ci, "run", side_effect=[
                  subprocess.CalledProcessError(1, "semgrep"), "", "",
              ]) as run):
            self.assertEqual(ci.main(), 1)
            self.assertEqual([call.args[0] for call in run.call_args_list],
                             ["semgrep", "trivy", "osv-scanner"])


if __name__ == "__main__":
    # Include the local CLI and offline SDK fixtures in hosted CI as well.
    import sys

    sys.path.insert(0, str(ci.ROOT))
    import test_android_e2e
    import test_android_preflight
    import test_play_internal

    import test_validate

    def load_tests(loader, tests, pattern):
        for module in (test_android_e2e, test_android_preflight, test_validate, test_play_internal):
            tests.addTests(loader.loadTestsFromModule(module))
        return tests

    unittest.main()
