"""Run the live monitoring test twice on a clean Android emulator."""

import argparse
import os
import re
import shutil
import socket
import subprocess
import tempfile
import time
import uuid
from pathlib import Path

from e2e_process import process

ROOT = Path(__file__).resolve().parents[1]
APP_ID = "de.klerx.solarlocal"
TEST = "integration_test/live_monitor_test.dart"
SIMULATOR = (
    "rctclient[cli] @ git+https://github.com/svalouch/python-rctclient.git"
    "@636aabf077998f2e79f120acba3fcca160ff2026"
)
SIMULATOR_ADDRESS = ("127.0.0.1", 8899)


def wait_for_simulator(simulator):
    deadline = time.monotonic() + 60
    while simulator.poll() is None and time.monotonic() < deadline:
        try:
            with socket.create_connection(SIMULATOR_ADDRESS, timeout=1):
                return
        except OSError:
            time.sleep(0.2)
    raise RuntimeError("The RCT reference simulator did not start on TCP port 8899.")


def adb_output(serial, *args):
    try:
        result = subprocess.run(
            ["adb", "-s", serial, *args],
            check=False,
            capture_output=True,
            text=True,
            timeout=8,
        )
    except subprocess.TimeoutExpired:
        return ""
    return result.stdout.strip() if result.returncode == 0 else ""


def owns(serial, name):
    return adb_output(serial, "emu", "avd", "name").splitlines()[:1] == [name]


def free_port():
    for port in range(5584, 5553, -2):
        try:
            with socket.socket() as console, socket.socket() as bridge:
                console.bind(("127.0.0.1", port))
                bridge.bind(("127.0.0.1", port + 1))
                return port
        except OSError:
            continue
    raise RuntimeError("No free Android emulator port pair")


def disposable(template):
    # Copy hardware settings only, never userdata, snapshots or external disks.
    home = Path(os.environ.get("ANDROID_USER_HOME", Path.home() / ".android"))
    avds = Path(os.environ.get("ANDROID_AVD_HOME", home / "avd"))
    if template is None:
        names = sorted(f.stem for f in avds.glob("*.ini") if f.is_file())
        if not names:
            raise RuntimeError(
                "No Android AVD found; create one before running this test."
            )
        template = names[0]
    pointer = avds / (template + ".ini")
    if not pointer.is_file():
        raise RuntimeError(
            f"Missing {template}; use emulator -list-avds and --avd NAME"
        )
    meta = dict(
        line.split("=", 1)
        for line in pointer.read_text(encoding="utf-8-sig").splitlines()
        if "=" in line
    )
    config = (Path(meta["path"]) / "config.ini").read_text(encoding="utf-8-sig")
    name = "solar_ci_" + uuid.uuid4().hex[:12]
    with tempfile.TemporaryDirectory(prefix="solar-avd-") as tmp:
        folder = Path(tmp) / (name + ".avd")
        folder.mkdir()
        settings = [
            line
            for line in config.splitlines()
            if not line.partition("=")[0].strip().lower().endswith(".path")
        ]
        (folder / "config.ini").write_text("\n".join(settings) + "\n", encoding="utf-8")
        (Path(tmp) / (name + ".ini")).write_text(
            f"avd.ini.encoding=UTF-8\npath={folder}\ntarget={meta['target']}\n",
            encoding="utf-8",
        )
        subprocess.run(["adb", "start-server"], check=True, timeout=30)
        port = free_port()
        serial = f"emulator-{port}"
        print(f"Starting temporary {name} from {template} on {serial}", flush=True)
        with process(
            [
                "emulator",
                "-avd",
                name,
                "-port",
                str(port),
                "-no-window",
                "-no-audio",
                "-no-snapshot",
                "-read-only",
                "-gpu",
                "software",
                "-no-boot-anim",
            ],
            env={**os.environ, "ANDROID_AVD_HOME": tmp},
        ) as proc:
            try:
                deadline = time.monotonic() + 300
                while time.monotonic() < deadline:
                    if proc.poll() is not None:
                        raise RuntimeError(
                            f"Emulator exited before boot: {proc.returncode}"
                        )
                    if adb_output(
                        serial, "shell", "getprop", "sys.boot_completed"
                    ) == "1" and adb_output(
                        serial, "shell", "pm", "path", "android"
                    ).startswith("package:"):
                        if not owns(serial, name):
                            raise RuntimeError(
                                "Could not confirm temporary emulator identity"
                            )
                        print("Temporary emulator ready", flush=True)
                        return exercise(serial, name)
                    time.sleep(2)
                raise TimeoutError("Android did not boot in 300 seconds")
            finally:
                if proc.poll() is None and owns(serial, name):
                    adb_output(serial, "emu", "kill")
                    try:
                        proc.wait(timeout=25)
                    except subprocess.TimeoutExpired:
                        pass  # process() terminates the owned process tree.


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    target = parser.add_mutually_exclusive_group()
    target.add_argument(
        "--avd", help="Template for a temporary emulator (default: first AVD by name)"
    )
    target.add_argument(
        "device", nargs="?", help="Existing clean emulator, e.g. emulator-5554"
    )
    args = parser.parse_args()
    if args.device is not None:
        if not re.fullmatch(r"emulator-[0-9]+", args.device):
            parser.error("Select an Android emulator for the integration test.")
        return exercise(args.device)
    if args.avd is not None and not re.fullmatch(
        r"[A-Za-z0-9_][A-Za-z0-9_.-]*", args.avd
    ):
        parser.error("Supply a valid AVD name.")
    return disposable(args.avd)


def exercise(device, name=None):
    adb = ["adb", "-s", device]

    def boot_id():
        value = adb_output(device, "shell", "cat", "/proc/sys/kernel/random/boot_id")
        try:
            return uuid.UUID(value)
        except ValueError as exc:
            raise RuntimeError("Cannot verify emulator boot identity") from exc

    def require_ownership():
        # A different emulator can reuse this serial while a phase runs.
        if name is None:
            if boot_id() != initial_boot:
                raise RuntimeError("Explicit emulator boot identity changed")
        elif not owns(device, name):
            raise RuntimeError("Could not confirm temporary emulator identity")

    def app_installed():
        result = subprocess.run(
            [*adb, "shell", "pm", "list", "packages", APP_ID],
            check=True,
            capture_output=True,
            text=True,
            timeout=15,
        )
        return f"package:{APP_ID}" in result.stdout.splitlines()

    initial_boot = boot_id() if name is None else None
    if app_installed():
        raise SystemExit("RCT Monitor is already installed. Use a disposable emulator.")
    require_ownership()
    installation_attempted = False

    # Keep cold-cache downloads and builds outside the listener readiness budget.
    simulator_args = ["--from", SIMULATOR, "rctclient", "simulator"]
    print("Preparing pinned RCT simulator dependencies", flush=True)
    subprocess.run(
        ["uvx", *simulator_args, "--help"],
        cwd=ROOT,
        check=True,
        timeout=300,
        stdout=subprocess.DEVNULL,
    )

    with socket.socket() as port_check:
        port_check.bind(SIMULATOR_ADDRESS)

    with process(
        [
            "uvx",
            "--offline",
            *simulator_args,
            "--host",
            SIMULATOR_ADDRESS[0],
            "--port",
            str(SIMULATOR_ADDRESS[1]),
        ],
        cwd=ROOT,
    ) as simulator:
        try:
            wait_for_simulator(simulator)
            if name is None and app_installed():
                raise RuntimeError("App appeared during setup; leaving it untouched")

            def run_phase(*options):
                nonlocal installation_attempted
                command = [
                    shutil.which("flutter") or "flutter",
                    "test",
                    "-d",
                    device,
                    "--no-uninstall",
                    *options,
                    TEST,
                ]
                for attempt in range(2):
                    require_ownership()
                    with tempfile.TemporaryFile() as log:
                        with process(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT) as flutter:
                            installation_attempted = True
                            try:
                                status = flutter.wait(timeout=900)
                            finally:
                                log.seek(0)
                                output = log.read().decode(errors="replace")
                                print(output, flush=True)
                    if not status:
                        return
                    # DDS is required by Flutter's integration-test VM proxy.
                    # Only retry a loader failure, never an app assertion.
                    if attempt or not re.search(
                        r'Failed to load "[^"]*live_monitor_test\.dart": Failed to start Dart Development Service',
                        output,
                    ):
                        raise subprocess.CalledProcessError(status, command)
                    print("DDS failed during test loading; retrying this phase once", flush=True)
                    require_ownership()
                    subprocess.run(
                        [*adb, "shell", "am", "force-stop", APP_ID], check=True, timeout=15
                    )

            run_phase()
            require_ownership()
            subprocess.run(
                [*adb, "shell", "am", "force-stop", APP_ID], check=True, timeout=15
            )
            run_phase("--dart-define=RCT_RESTORE_SETUP=true")
        finally:
            if name is None and installation_attempted:
                subprocess.run([*adb, "wait-for-device"], check=True, timeout=30)
                require_ownership()
                if app_installed():
                    require_ownership()
                    subprocess.run([*adb, "uninstall", APP_ID], check=True, timeout=30)


if __name__ == "__main__":
    main()
