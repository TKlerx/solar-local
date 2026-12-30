"""Reject non-Dev or incorrectly versioned packages before signing."""

import os
from pathlib import Path
import re
import subprocess
import sys


apk, run = sys.argv[1:]
aapt = Path(os.environ['ANDROID_HOME']) / 'build-tools/36.0.0/aapt2'
if os.name == 'nt':
    aapt = aapt.with_suffix('.exe')
info = subprocess.check_output([aapt, 'dump', 'badging', apk], encoding='utf-8')
if not run.isdecimal() or not re.search(
    rf"^package: name='de\.klerx\.solarlocal\.dev' versionCode='{run}' "
    rf"versionName='[^']+-dev\.{run}'", info, re.MULTILINE,
) or "application-label:'Solaranlage Dev'" not in info.splitlines():
    raise SystemExit('Expected Solaranlage Dev with the current run number')
print(info.splitlines()[0])
