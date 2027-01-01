"""Run RCT Monitor checks in this checkout (Python 3.10+).

quick (default): device-free CI checks.
partial CHECK...: selected checks with prerequisites; see --list.
full: quick, security, isolated mutations, Android build/notices and E2E,
plus host desktop E2E on Windows or Linux and Android preflight on Windows.
Android E2E uses a disposable emulator unless --emulator is supplied.

--plan and --list do not execute commands or write reports. Other runs write
summary.json and per-check logs under --report-dir (default build/validation).
--json emits one summary on stdout. Exit 0: passed or preview; 1: failure;
2: incomplete (including platform skips) or invalid command line.
"""
import argparse
import json
import os
import re
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent
QUICK = ('pub', 'ci-runner', 'codeint', 'format', 'analyze', 'test')
COMMANDS = {
    'pub': 'flutter pub get --enforce-lockfile',
    'ci-runner': 'python -B tool/test_ci.py',
    'codeint': 'python -B -c "from tool import ci; ci.quality()"',
    'format': 'dart format --output=none --set-exit-if-changed bin lib test integration_test tool',
    'analyze': 'flutter analyze --no-pub',
    'test': 'flutter test --no-pub',
    'security': 'python -B tool/ci.py --security',
    'mutation': 'python -B -c "from tool import ci; ci.mutations()"',
    'android-preflight': 'python tool/android_preflight.py',
    'windows': 'flutter build windows --release',
    'windows-smoke': 'Solaranlage.exe',
    'windows-e2e': 'python tool/desktop_e2e.py',
    'linux': 'flutter build linux --release',
    'linux-e2e': 'python tool/desktop_e2e.py',
    'android': 'flutter build apk --release',
    'notices': 'python tool/check_android_notices.py build/app/outputs/flutter-apk/app-release.apk',
    'android-e2e': 'python tool/android_e2e.py',
}
DEPS = {'pub': (), 'ci-runner': (), 'codeint': (), 'security': (), 'android-preflight': (),
        'windows-smoke': ('windows',), 'windows-e2e': ('windows',),
        'notices': ('android',), 'linux-e2e': ('linux',)}
BUNDLE = ROOT / 'build/windows/x64/runner/Release'
BUNDLE_FILES = ('Solaranlage.exe', 'flutter_windows.dll', 'file_selector_windows_plugin.dll',
                'sqlite3.dll', 'data/app.so')


def skip_reason(name, args):
    if name.startswith('windows') or name == 'android-preflight':
        if sys.platform != 'win32':
            return 'requires Windows'
        if name == 'windows-smoke' and not args.windows_smoke:
            return 'requires --windows-smoke in an empty disposable user profile'
    if name.startswith('linux') and sys.platform != 'linux':
        return 'requires Linux'


def missing_tool(name, command):
    if name == 'windows-smoke':
        return None  # The executable is produced and verified by windows.
    if name == 'linux-e2e' and not (os.getenv('DISPLAY') or os.getenv('WAYLAND_DISPLAY')):
        return 'requires a graphical session'
    extra = {'android-e2e': ['adb', 'uvx'], 'codeint': ['npx'], 'mutation': ['dart']}
    if name == 'android-e2e' and not command[-1].startswith('emulator-'):
        extra[name].append('emulator')
    for tool in [command[0], *extra.get(name, [])]:
        if not shutil.which(tool):
            return 'missing ' + tool
    return None


def package_windows(archive):
    for file in BUNDLE_FILES:
        if not (BUNDLE / file).is_file():
            raise RuntimeError('Missing bundle file: ' + file)
    shutil.make_archive(str(archive.with_suffix('')), 'zip', root_dir=BUNDLE)


def child_env():
    env = os.environ.copy()
    if os.name == 'nt':
        # Repeated shell activation can push PATH over cmd.exe's 8191 character limit.
        env['PATH'] = os.pathsep.join(dict.fromkeys(env.get('PATH', '').split(os.pathsep)))
    return env


def execute(name, command, log):
    with log.open('wb') as output:
        options = dict(cwd=ROOT, env=child_env(), stdout=output, stderr=subprocess.STDOUT)
        if name == 'windows-smoke':
            options['cwd'] = BUNDLE
            with subprocess.Popen([str(BUNDLE / 'Solaranlage.exe')], **options) as app:
                try:
                    code = app.wait(timeout=8)
                    raise RuntimeError(f'Exited during startup ({code})')
                except subprocess.TimeoutExpired:
                    app.terminate()
            return
        command = [shutil.which(command[0]), *command[1:]]
        subprocess.run(command, check=True, **options)
        if name == 'windows':
            package_windows(ROOT / 'build/Solaranlage-Windows-x64.zip')


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('mode', nargs='?', default='quick', choices=['quick', 'partial', 'full'])
    parser.add_argument('checks', nargs='*')
    parser.add_argument('--list', action='store_true')
    parser.add_argument('--plan', action='store_true')
    parser.add_argument('--json', action='store_true')
    parser.add_argument('--report-dir', type=Path, default=ROOT / 'build/validation')
    device = parser.add_mutually_exclusive_group()
    device.add_argument('--avd', help='template for a disposable headless emulator')
    device.add_argument('--emulator', help='clean disposable Android emulator ID')
    parser.add_argument('--windows-smoke', action='store_true',
                        help='launch app for eight seconds; disposable blank user profile only')
    args = parser.parse_args()
    if args.avd is not None and not re.fullmatch(r'[A-Za-z0-9_][A-Za-z0-9_.-]*', args.avd):
        parser.error('invalid AVD name')
    if args.emulator is not None and not re.fullmatch(r'emulator-[0-9]+', args.emulator):
        parser.error('expected emulator-N')
    if (args.mode == 'partial') != bool(args.checks) or set(args.checks) - COMMANDS.keys():
        parser.error('use partial CHECK... with names from --list')
    try:
        return validate(args)
    except OSError as exc:
        error = dict(mode=args.mode, status='failed', error=str(exc), checks=[])
        print(json.dumps(error) if args.json else str(exc))
        return 1


def validate(args):
    selected = set(COMMANDS if args.list or args.mode == 'full' else args.checks or QUICK)
    if args.mode == 'full' and not args.list:
        selected = {name for name in selected if not skip_reason(name, args)}
    for name in reversed(COMMANDS):  # Commands are in prerequisite order.
        if name in selected and not skip_reason(name, args):
            selected.update(DEPS.get(name, ('pub',)))

    preview = args.plan or args.list
    if not preview:
        args.report_dir.mkdir(parents=True, exist_ok=True)
    rows = {}
    for name in COMMANDS:
        if name not in selected:
            continue
        command = shlex.split(COMMANDS[name])
        if command[0] == 'python':
            command[0] = sys.executable
        if name == 'android-e2e' and (args.avd or args.emulator):
            command.extend([args.emulator] if args.emulator else ['--avd', args.avd])
        deps = DEPS.get(name, ('pub',))
        row = rows[name] = dict(name=name, command=command, status='planned', requires=deps)
        if reason := skip_reason(name, args):
            row.update(status='skipped', reason=reason)
        elif not preview and any(rows[d]['status'] != 'passed' for d in deps):
            row.update(status='blocked', reason='requires ' + ', '.join(deps))
        elif reason := missing_tool(name, command):
            row.update(status='unavailable', reason=reason)
        elif not preview:
            start = time.monotonic()
            log = args.report_dir / (name + '.log')
            row['log'] = str(log)
            print(f'{name}: {log}', file=sys.stderr, flush=True)
            try:
                execute(name, command, log)
                row.update(status='passed', exit_code=0)
            except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
                row.update(status='failed', reason=str(exc))
                if isinstance(exc, subprocess.CalledProcessError):
                    row['exit_code'] = exc.returncode
                    if name == 'android-preflight' and exc.returncode == 2:
                        row.update(status='unavailable', reason='missing SDK markers; see log')
            row['seconds'] = round(time.monotonic() - start, 2)
        if not args.json:
            print(name, row['status'], row.get('reason', ''), ' '.join(command) if preview else '')

    states = {row['status'] for row in rows.values()}
    status = ('planned' if preview else 'failed' if 'failed' in states else
              'passed' if states == {'passed'} else 'incomplete')
    report = json.dumps(dict(mode='list' if args.list else args.mode, status=status, checks=list(rows.values())), indent=2)
    if not preview:
        (args.report_dir / 'summary.json').write_text(report + '\n', encoding='utf-8')
    print(report if args.json else status)
    return {'failed': 1, 'incomplete': 2}.get(status, 0)


if __name__ == '__main__':
    sys.exit(main())