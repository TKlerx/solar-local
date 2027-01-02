import os
import sys
import tempfile
import unittest
from contextlib import ExitStack
from pathlib import Path
from unittest.mock import patch

with patch.object(sys, "path", [str(Path(__file__).resolve().parent), *sys.path]):
    import android_e2e as runner


class AndroidRunnerTest(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        home = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        stack.enter_context(patch.dict(os.environ, ANDROID_AVD_HOME=str(home)))
        (home / "Test.ini").write_text(
            f"path={home}\ntarget=android-35\n", encoding="utf8"
        )
        (home / "config.ini").write_text("hw.ramSize=2048\nsdcard.path=private.img\n")
        (home / "userdata.img").touch()
        self.process = stack.enter_context(patch.object(runner, "process"))
        child = self.process.return_value.__enter__.return_value
        child.poll.return_value = None
        self.adb = stack.enter_context(patch.object(runner.subprocess, "run"))
        self.adb.return_value.returncode = 0
        self.adb.return_value.stdout = "11111111-1111-4111-8111-111111111111\n"
        stack.enter_context(patch.object(runner, "wait_for_simulator"))
        stack.enter_context(patch.object(runner, "socket"))
        stack.enter_context(patch.object(runner.shutil, "which", return_value="flutter"))
        child.wait.return_value = 0

    def invoke(self, *args):
        with patch.object(sys, "argv", ["runner", *args]):
            runner.main()

    def test_existing_serial_runs_both_phases_without_stopping_device(self):
        self.invoke("emulator-5554")
        commands = [c.args[0] for c in self.process.call_args_list]
        self.assertEqual([cmd[0] for cmd in commands], ["uvx", "flutter", "flutter"])
        self.assertIn("--offline", commands[0])
        self.assertEqual(commands[1][3], "emulator-5554")
        for phase in commands[1:]:
            self.assertNotIn("--no-dds", phase)
            self.assertIn("--no-uninstall", phase)
            self.assertEqual(phase[-1], runner.TEST)
        self.assertIn("--dart-define=RCT_RESTORE_SETUP=true", commands[2])
        self.assertFalse(any("kill" in c.args[0] for c in self.adb.call_args_list))

    def phase_results(self, *outputs):
        child = self.process.return_value.__enter__.return_value
        results = iter(outputs)

        def wait(timeout):
            output = next(results)
            if output:
                self.process.call_args.kwargs['stdout'].write(output)
                child.returncode = 1
                return 1
            return 0

        child.wait.side_effect = wait

    dds_error = b'Failed to load "live_monitor_test.dart": Failed to start Dart Development Service\n'

    def test_dds_failure_retries_restore_only_once(self):
        self.phase_results(None, self.dds_error, None)
        self.invoke('emulator-5554')
        commands = [c.args[0] for c in self.process.call_args_list]
        self.assertEqual(len(commands), 4)
        self.assertEqual(commands[2], commands[3])
        self.assertIn('--dart-define=RCT_RESTORE_SETUP=true', commands[3])

    def test_second_dds_failure_is_fatal(self):
        self.phase_results(None, self.dds_error, self.dds_error)
        with self.assertRaises(runner.subprocess.CalledProcessError):
            self.invoke('emulator-5554')
        self.assertEqual(self.process.call_count, 4)

    def test_assertion_failure_is_fatal_without_retry(self):
        self.phase_results(None, b'Expected: zero watts')
        with self.assertRaises(runner.subprocess.CalledProcessError):
            self.invoke('emulator-5554')
        self.assertEqual(self.process.call_count, 3)

    def explicit_run(self, event=None):
        # A serial can point to another AVD after a disconnect. The replacement
        # already has the app; the original starts empty.
        identity = "Original"
        installed = False
        actions = []

        def replace():
            nonlocal identity, installed
            identity = "Replacement"
            installed = True

        def ready(_):
            nonlocal installed
            if event == "external-install":
                installed = True
            if event == "startup-failure":
                # An unrelated install on the same AVD, before Flutter ran.
                installed = True
                raise RuntimeError("simulator failed")
            if event == "empty-replacement":
                replace()
                installed = False
            if event in ("startup", "replacement-failure"):
                replace()
                if event == "replacement-failure":
                    raise RuntimeError("simulator failed")

        def launch(command, **kwargs):
            nonlocal installed
            if command[0] == "flutter":
                actions.append((identity, "flutter"))
                installed = True
            return self.process.return_value

        def respond(command, **kwargs):
            nonlocal identity
            if event == "first-query" and "packages" in command:
                identity = "Replacement"
            if command[-1] == "wait-for-device" and event == "cleanup":
                replace()
            output = ""
            if command[-3:] == ["emu", "avd", "name"]:
                output = identity + "\nOK\n"
            elif command[-1] == "/proc/sys/kernel/random/boot_id":
                prefix = "11111111" if identity == "Original" else "22222222"
                output = f"{prefix}-1111-4111-8111-111111111111\n"
                if event == "unknown":
                    output = ""
            elif "packages" in command and installed:
                output = f"package:{runner.APP_ID}\n"
            for action in ("force-stop", "uninstall", "kill"):
                if action in command:
                    actions.append((identity, action))
            return runner.subprocess.CompletedProcess(command, 0, stdout=output)

        runner.wait_for_simulator.side_effect = ready
        self.adb.side_effect = respond
        self.process.side_effect = launch
        error = None
        try:
            self.invoke("emulator-5554")
        except (RuntimeError, SystemExit) as exc:
            error = exc
        return actions, error

    def test_explicit_unknown_boot_identity_blocks_launch(self):
        actions, error = self.explicit_run("unknown")
        self.assertEqual(actions, [])
        self.assertIsNotNone(error)
        self.process.assert_not_called()

    def test_explicit_app_appearing_during_setup_is_preserved(self):
        actions, error = self.explicit_run("external-install")
        self.assertEqual(actions, [])
        self.assertIsNotNone(error)

    def test_explicit_startup_failure_never_uninstalls_unrelated_app(self):
        actions, error = self.explicit_run("startup-failure")
        self.assertEqual(str(error), "simulator failed")
        self.assertEqual(actions, [])

    def test_explicit_startup_failure_spares_replacement_install(self):
        actions, error = self.explicit_run("replacement-failure")
        self.assertEqual(str(error), "simulator failed")
        self.assertEqual(actions, [])

    def test_explicit_reassignment_during_startup_blocks_all_mutations(self):
        actions, error = self.explicit_run("startup")
        self.assertEqual(actions, [])
        self.assertIsNotNone(error)

    def test_explicit_replacement_during_first_package_query_is_rejected(self):
        actions, error = self.explicit_run("first-query")
        self.assertEqual(actions, [])
        self.assertIsNotNone(error)
        self.process.assert_not_called()

    def test_explicit_empty_replacement_is_not_a_valid_target(self):
        actions, error = self.explicit_run("empty-replacement")
        self.assertEqual(actions, [])
        self.assertIsNotNone(error)

    def test_explicit_reassignment_during_cleanup_spares_replacement(self):
        actions, _ = self.explicit_run("cleanup")
        self.assertEqual(actions, [("Original", "flutter"), ("Original", "force-stop"),
                                   ("Original", "flutter")])

    def test_explicit_stable_device_removes_test_install_only(self):
        actions, error = self.explicit_run()
        self.assertIsNone(error)
        self.assertEqual(actions, [("Original", "flutter"), ("Original", "force-stop"),
                                   ("Original", "flutter"), ("Original", "uninstall")])

    def test_dependency_failure_stops_before_simulator_and_flutter(self):
        def fail_setup(command, **kwargs):
            if command[0] == "uvx":
                self.assertIn(runner.SIMULATOR, command)
                self.assertTrue(kwargs["check"])
                self.assertGreater(kwargs["timeout"], 60)
                raise runner.subprocess.CalledProcessError(1, command)
            return self.adb.return_value

        self.adb.side_effect = fail_setup
        with self.assertRaises(runner.subprocess.CalledProcessError):
            self.invoke("emulator-5554")
        self.process.assert_not_called()

    def emulate(self, foreign=False):
        self.killed = []

        def respond(cmd, **kwargs):
            result = self.adb.return_value
            result.stdout = ""
            if cmd[-1] == "sys.boot_completed":
                result.stdout = "1"
            elif cmd[-1] == "android":
                result.stdout = "package:android"
            elif cmd[-1] == "name":
                launch = self.process.call_args_list[0]
                self.tmp = Path(launch.kwargs["env"]["ANDROID_AVD_HOME"])
                name = launch.args[0][2]
                folder = self.tmp / (name + ".avd")
                self.assertEqual(
                    (folder / "config.ini").read_text(), "hw.ramSize=2048\n"
                )
                self.assertFalse((folder / "userdata.img").exists())
                result.stdout = "other" if foreign else name + "\nOK"
            elif cmd[-1] == "kill":
                self.killed.append(cmd[2])
            return result

        self.adb.side_effect = respond

    def test_default_is_disposable(self):
        self.emulate()
        self.invoke()
        self.assertEqual(self.killed, [self.process.call_args_list[2].args[0][3]])
        self.assertFalse(self.tmp.exists())

    def test_failure_removes_owned_emulator(self):
        self.emulate()
        runner.wait_for_simulator.side_effect = RuntimeError("simulator failed")
        with self.assertRaisesRegex(RuntimeError, "simulator failed"):
            self.invoke("--avd", "Test")
        self.assertEqual(len(self.killed), 1)
        self.assertFalse(self.tmp.exists())

    def test_foreign_emulator_is_not_used_or_killed(self):
        self.emulate(foreign=True)
        with self.assertRaisesRegex(RuntimeError, "identity"):
            self.invoke()
        self.assertEqual(self.process.call_count, 1)
        self.assertEqual(self.killed, [])
        self.assertFalse(self.tmp.exists())

    def test_existing_installation_is_not_modified(self):
        def installed(command, **kwargs):
            output = "11111111-1111-4111-8111-111111111111\n"
            if "packages" in command:
                output = "package:" + runner.APP_ID
            return runner.subprocess.CompletedProcess(command, 0, stdout=output)

        self.adb.side_effect = installed
        with self.assertRaises(SystemExit):
            self.invoke("emulator-5554")
        self.process.assert_not_called()
        self.assertEqual(self.adb.call_count, 2)
        self.assertIn("packages", self.adb.call_args.args[0])

    def assert_replacement_untouched(self, boundary):
        self.emulate()
        respond = self.adb.side_effect
        replaced = False
        actions = []

        def reassign():
            nonlocal replaced
            replaced = True

        def adb(command, **kwargs):
            result = respond(command, **kwargs)
            if replaced and command[-1] == "name":
                result.stdout = "other\nOK"
            for action in ("force-stop", "uninstall", "kill"):
                if action in command:
                    if replaced:
                        actions.append(action)
                    if action == "force-stop" and boundary == "after-stop":
                        reassign()
            return result

        def launch(command, **kwargs):
            if command[0] == "flutter" and replaced:
                actions.append("flutter")
            return self.process.return_value

        self.adb.side_effect = adb
        self.process.side_effect = launch
        if boundary == "startup":
            runner.wait_for_simulator.side_effect = lambda _: reassign()
        elif boundary == "after-setup":
            child = self.process.return_value.__enter__.return_value
            child.wait.side_effect = lambda **kwargs: reassign() or 0

        error = None
        try:
            self.invoke()
        except RuntimeError as exc:
            error = exc
        self.assertTrue(replaced, "Did not reach the reassignment boundary")
        self.assertEqual(actions, [], "Commands sent to the replacement emulator")
        self.assertIsNotNone(error, "Lost ownership must fail the run")
        self.assertFalse(self.tmp.exists())

    def test_reassignment_during_simulator_start_blocks_setup(self):
        self.assert_replacement_untouched("startup")

    def test_reassignment_after_setup_blocks_force_stop(self):
        self.assert_replacement_untouched("after-setup")

    def test_reassignment_after_force_stop_blocks_restore(self):
        self.assert_replacement_untouched("after-stop")

    def test_serial_reassigned_before_cleanup(self):
        self.emulate()

        def replace_device(_):
            self.emulate(foreign=True)
            raise RuntimeError("lost device")

        runner.wait_for_simulator.side_effect = replace_device
        with self.assertRaisesRegex(RuntimeError, "lost device"):
            self.invoke()
        self.assertFalse(self.killed)
        self.assertFalse(self.tmp.exists())
        self.assertFalse(any("uninstall" in c.args[0] for c in self.adb.call_args_list))


if __name__ == "__main__":
    unittest.main()
