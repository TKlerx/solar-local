"""CLI contracts: avoid false green results and accidental worktree/device changes."""
import contextlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

import validate


def cli(*args):
    return subprocess.run([sys.executable, str(Path(__file__).with_name('validate.py')),
                           *args, '--json'], text=True, capture_output=True)


class Validation(unittest.TestCase):
    def test_quick_plan_has_shared_checks_once_and_no_side_effects(self):
        with tempfile.TemporaryDirectory() as tmp:
            dest = Path(tmp) / 'reports'
            result = cli('quick', '--plan', '--report-dir', str(dest))
            self.assertEqual(result.returncode, 0, result.stderr)
            rows = json.loads(result.stdout)['checks']
            self.assertEqual([r['name'] for r in rows], ['pub', 'ci-runner', 'codeint', 'format', 'analyze', 'test'])
            self.assertTrue(all(r['status'] in ('planned', 'unavailable') for r in rows))
            self.assertFalse(dest.exists())

    def test_partial_reports_missing_tool_without_running_dependents(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, PATH=tmp):
            result = cli('partial', 'test', 'analyze', 'test', '--report-dir', tmp)
            self.assertEqual(result.returncode, 2)
            report = json.loads(result.stdout)
            self.assertEqual(report, json.loads((Path(tmp) / 'summary.json').read_text()))
            self.assertEqual([(r['name'], r['status']) for r in report['checks']],
                             [('pub', 'unavailable'), ('analyze', 'blocked'), ('test', 'blocked')])

    def test_full_exposes_native_checks_without_implicit_install_or_app_launch(self):
        result = cli('full', '--plan')
        rows = {r['name']: r for r in json.loads(result.stdout)['checks']}
        self.assertTrue({'codeint', 'mutation', 'security', 'android', 'notices'} <= rows.keys())
        self.assertEqual(rows['android']['command'], ['flutter', 'build', 'apk', '--release'])
        self.assertEqual(rows['notices']['requires'], ['android'])
        self.assertEqual(rows['android-e2e']['command'], [sys.executable, 'tool/android_e2e.py'])
        self.assertEqual('android-preflight' in rows, sys.platform == 'win32')
        self.assertNotIn('windows-smoke', rows)
        for host, platform in [('windows', 'win32'), ('linux', 'linux')]:
            self.assertEqual(host + '-e2e' in rows, sys.platform == platform)
            if platform == sys.platform:
                self.assertEqual(rows[host + '-e2e']['requires'], [host])
        self.assertEqual(cli('partial', 'android-e2e', '--emulator', 'physical').returncode, 2)
        self.assertEqual(cli('partial', 'unknown').returncode, 2)

    def test_independent_windows_preflight(self):
        rows = json.loads(cli('partial', 'android-preflight', '--plan').stdout)['checks']
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['command'], [sys.executable, 'tool/android_preflight.py'])
        self.assertEqual(rows[0]['requires'], [])
        self.assertEqual(rows[0]['status'], 'planned' if sys.platform == 'win32' else 'skipped')

    def test_list_does_not_claim_to_be_quick(self):
        data = json.loads(cli('--list').stdout)
        self.assertEqual(data['mode'], 'list')
        self.assertEqual(data['status'], 'planned')

    def test_emulator_selection(self):
        manual = cli('partial', 'android-e2e', '--emulator', 'emulator-5554', '--plan')
        self.assertEqual(json.loads(manual.stdout)['checks'][-1]['command'][-1], 'emulator-5554')
        self.assertEqual(cli('partial', 'android-e2e', '--avd', '../invalid', '--plan').returncode, 2)
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, PATH=tmp):
            plan = cli('partial', 'android-e2e', '--plan')
            self.assertEqual(json.loads(plan.stdout)['checks'][-1]['status'], 'unavailable')

        custom = cli('partial', 'android-e2e', '--avd', 'Test_35', '--plan')
        self.assertEqual(json.loads(custom.stdout)['checks'][-1]['command'][-2:], ['--avd', 'Test_35'])

    def test_windows_package_verifies_bundle_before_archiving(self):
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / 'Release'
            archive = Path(tmp) / 'app.zip'
            with patch.object(validate, 'BUNDLE', bundle):
                with self.assertRaises(RuntimeError):
                    validate.package_windows(archive)
                self.assertFalse(archive.exists())
                for name in validate.BUNDLE_FILES:
                    file = bundle / name
                    file.parent.mkdir(parents=True, exist_ok=True)
                    file.write_bytes(b'fixture')
                validate.package_windows(archive)
                with ZipFile(archive) as package:
                    self.assertTrue(set(validate.BUNDLE_FILES) <= set(package.namelist()))

    def test_preflight_missing_markers_are_incomplete(self):
        with tempfile.TemporaryDirectory() as tmp:
            argv = ['validate.py', 'partial', 'android-preflight', '--json', '--report-dir', tmp]
            out = io.StringIO()
            with (patch.object(sys, 'argv', argv), patch.object(sys, 'platform', 'win32'),
                  contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()),
                  patch.dict(validate.COMMANDS, {'android-preflight': 'python -c exit(2)'})):
                self.assertEqual(validate.main(), 2)
            report = json.loads(out.getvalue())
            self.assertEqual(report['status'], 'incomplete')
            self.assertEqual(report['checks'][0]['exit_code'], 2)

    def test_bad_report_dir_still_emits_failure_json(self):
        result = cli('partial', 'android-e2e', '--report-dir', __file__)
        self.assertEqual(result.returncode, 1)
        self.assertIn('error', json.loads(result.stdout))

    def test_child_failure_logs_output_and_blocks_dependent_build(self):
        with tempfile.TemporaryDirectory() as tmp:
            argv = ['validate.py', 'partial', 'notices', '--json', '--report-dir', tmp]
            out = io.StringIO()
            with patch.object(sys, 'argv', argv), contextlib.redirect_stdout(out), \
                    contextlib.redirect_stderr(io.StringIO()), \
                    patch.dict(validate.COMMANDS, pub='python -c print(123);exit(7)'):
                self.assertEqual(validate.main(), 1)
            rows = json.loads(out.getvalue())['checks']
            self.assertEqual([r['status'] for r in rows], ['failed', 'blocked', 'blocked'])
            self.assertEqual(rows[0]['exit_code'], 7)
            self.assertEqual((Path(tmp) / 'pub.log').read_text().strip(), '123')

    @unittest.skipUnless(sys.platform == 'win32', 'cmd.exe PATH limit')
    def test_long_windows_path_deduplicated_in_child_only(self):
        path = ';'.join(['C:/a', 'C:/b'] * 1000)
        with patch.dict(os.environ, PATH=path):
            child = validate.child_env()
            self.assertEqual(child['PATH'], 'C:/a;C:/b')
            self.assertEqual(os.environ['PATH'], path)

    def test_local_commands_match_repository_sources(self):
        workflows = validate.ROOT / '.github/workflows'
        android = (workflows / 'android.yml').read_text(encoding='utf-8')
        windows = (workflows / 'windows.yml').read_text(encoding='utf-8')
        ci = (validate.ROOT / 'tool/ci.py').read_text(encoding='utf-8')
        import ast
        calls = [node for node in ast.walk(ast.parse(ci)) if isinstance(node, ast.Call)
                 and isinstance(node.func, ast.Name) and node.func.id == 'check']
        commands = [[arg.value for arg in call.args[2:] if isinstance(arg, ast.Constant)]
                    for call in calls]
        for name in ('pub', 'format', 'analyze', 'test'):
            self.assertIn(validate.COMMANDS[name].split(), commands)
        self.assertIn(validate.COMMANDS['android'], android)
        for name, function in [('codeint', 'quality'), ('mutation', 'mutations')]:
            self.assertIn('ci.' + function + '()', validate.COMMANDS[name])
        self.assertEqual(validate.COMMANDS['security'], 'python -B tool/ci.py --security')
        for name in validate.BUNDLE_FILES:
            self.assertIn(name, windows)


if __name__ == '__main__':
    unittest.main()