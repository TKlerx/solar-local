"""Build and validate a signed Play release with an increasing version code."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
AAB = ROOT / "build/app/outputs/bundle/release/app-release.aab"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def run(program, *args, capture=False):
    executable = shutil.which(program)
    if not executable:
        raise SystemExit(f"Missing {program} on PATH")
    return subprocess.run([executable, *args], cwd=ROOT, check=True,
                          stdout=subprocess.PIPE if capture else None,
                          text=True).stdout


def next_code(source, last):
    if not 0 <= last < 2_100_000_000 or not 1 <= source <= 2_100_000_000:
        raise SystemExit("Invalid or exhausted Play version code")
    return max(source, last + 1)


def check_certificate(certificate, expected):
    if "Android Debug" in certificate:
        raise SystemExit("Debug certificate cannot sign a Play upload")
    match = re.search(r"SHA256:\s*([0-9A-Fa-f:]+)", certificate)
    actual = match[1].replace(":", "").upper() if match else ""
    if not re.fullmatch("[0-9A-F]{64}", actual):
        raise SystemExit("Missing upload certificate SHA-256")
    if expected is not None and actual != expected.replace(":", "").strip().upper():
        raise SystemExit("Upload certificate does not match Play Console")
    return match[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--last-code", required=True, type=int,
                        help="Highest version code across all Play tracks, 0 for first upload")
    parser.add_argument("--bundletool", type=Path, required=True)
    parser.add_argument("--upload-sha256", help="Upload certificate SHA-256 from Play Console")
    args = parser.parse_args()
    tool = args.bundletool.resolve()
    if not tool.is_file():
        parser.error("Provide the bundletool-all jar")
    config = os.environ.get("ORG_GRADLE_PROJECT_solarUploadProperties", "key.properties")
    if not (ROOT / "android" / config).is_file():
        parser.error("Configure android/key.properties with the existing upload key")
    version = re.search(r"^version:\s*([\d.]+)\+(\d+)\s*$",
                        (ROOT / "pubspec.yaml").read_text(), re.MULTILINE)
    if not version:
        parser.error("Expected a numeric version and build code in pubspec.yaml")
    code = next_code(int(version[2]), args.last_code)
    run("flutter", "pub", "get", "--enforce-lockfile")
    run("flutter", "build", "appbundle", "--release", f"--build-number={code}")
    verify(AAB, tool, version[1], code, args.upload_sha256)


def verify(bundle, tool, version_name, code, upload_sha256):
    run("java", "-jar", tool, "validate", f"--bundle={bundle}", capture=True)
    manifest = ET.fromstring(run("java", "-jar", tool, "dump", "manifest",
                                 f"--bundle={bundle}", capture=True))
    if (manifest.get("package") != "de.klerx.solarlocal"
            or manifest.get(ANDROID + "versionCode") != str(code)
            or manifest.get(ANDROID + "versionName") != version_name
            or manifest.find("application").get(ANDROID + "debuggable") == "true"):
        raise SystemExit("Unexpected application ID, version or debuggable build")
    target = manifest.find("uses-sdk").get(ANDROID + "targetSdkVersion")
    if int(target) < 36:
        raise SystemExit("Play releases require target SDK 36 or newer")
    bundle_config = run("java", "-jar", tool, "dump", "config",
                        f"--bundle={bundle}", capture=True)
    if "PAGE_ALIGNMENT_16K" not in bundle_config:
        raise SystemExit("Expected 16 KB page alignment for uncompressed native libraries")
    result = run("jarsigner", "-J-Duser.language=en", "-verify", bundle, capture=True)
    if "jar verified." not in result or "unsigned entries" in result:
        raise SystemExit("Bundle signature verification failed")
    certificate = run("keytool", "-J-Duser.language=en", "-printcert", "-jarfile",
                      bundle, capture=True)
    fingerprint = check_certificate(certificate, upload_sha256)
    run(sys.executable, "tool/check_android_notices.py", bundle)
    print(f"Version {version_name} ({code}) · Upload certificate SHA256: {fingerprint}")
    print(bundle)


if __name__ == "__main__":
    main()
