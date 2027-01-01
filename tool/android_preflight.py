"""Check Windows SDK markers offline; pins follow .github/workflows/android.yml."""

import json
import os
import re
import sys
from pathlib import Path

ANDROID_FILES = (
    "platform-tools/adb.exe",
    "platforms/android-35/android.jar",
    "platforms/android-36/android.jar",
    "build-tools/36.0.0/aapt2.exe",
    "ndk/28.2.13676358/ndk-build.cmd",
    "cmake/3.22.1/bin/cmake.exe",
)


def readable_file(path):
    try:
        if path.is_file():
            with path.open("rb"):
                return True
    except OSError:
        pass
    return False


def check_flutter():
    for entry in os.environ.get("PATH", "").split(os.pathsep):
        directory = entry.strip('"')
        if not directory.strip() or not (Path(directory) / "flutter.bat").is_file():
            continue
        if not readable_file(Path(directory) / "flutter.bat"):
            yield "First flutter.bat on PATH is unreadable"
        cache = Path(directory) / "cache/flutter.version.json"
        try:
            data = json.loads(cache.read_text(encoding="utf-8"))
            if isinstance(data, dict) and data.get("frameworkVersion") == "3.50.3":
                return
        except (OSError, ValueError, RecursionError):
            pass
        yield "First flutter.bat on PATH needs cache/flutter.version.json with frameworkVersion 3.50.3"
        return
    yield "Add the Flutter 3.50.3 bin directory containing flutter.bat to PATH"


def check_home(variable, files):
    value = os.environ.get(variable, "")
    if not value.strip():
        yield f"Set {variable} to the installation directory"
        return
    root = Path(value)
    for name in files:
        if not readable_file(root / name):
            yield f"Missing or unreadable: {variable}/{name}"
    if variable == "JAVA_HOME":
        try:
            release = (root / "release").read_text(encoding="utf-8")
        except (OSError, UnicodeError):
            release = ""
        if not re.search(r'^JAVA_VERSION="21(?:\.[0-9]+)*"$', release, re.MULTILINE):
            yield "JAVA_HOME/release must specify JAVA_VERSION for JDK 21"


def main():
    errors = list(check_flutter())
    errors.extend(check_home("JAVA_HOME", ("bin/java.exe", "bin/javac.exe")))
    errors.extend(check_home("ANDROID_HOME", ANDROID_FILES))
    if errors:
        print(*errors, sep="\n", file=sys.stderr)
        return 2
    print("Windows SDK markers only: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
