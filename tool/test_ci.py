import subprocess
import unittest
from unittest.mock import patch

import ci
import play_bundle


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

    import test_validate

    def load_tests(loader, tests, pattern):
        for module in (test_android_e2e, test_android_preflight, test_validate):
            tests.addTests(loader.loadTestsFromModule(module))
        return tests

    unittest.main()
