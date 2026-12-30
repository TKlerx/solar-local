"""Exercise the signing command on a validation APK with a disposable key."""

import base64
import hashlib
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
from unittest.mock import patch

from sign_android import sign


apk = Path(sys.argv[1]).resolve()
script = Path(__file__).with_name('sign_android.py').resolve()
with tempfile.TemporaryDirectory() as tmp:
    key = Path(tmp) / 'test.p12'
    output = Path(tmp) / 'solar-local.apk'
    env = dict(os.environ, ANDROID_KEYSTORE_PASSWORD=secrets.token_hex(16))
    env.pop('ANDROID_KEYSTORE_BASE64', None)
    opts = ['-storetype', 'PKCS12', '-keystore', str(key), '-alias', 'solar-local',
            '-storepass:env', 'ANDROID_KEYSTORE_PASSWORD']
    subprocess.run(['keytool', '-genkeypair', *opts, '-keyalg', 'RSA', '-keysize',
                    '2048', '-dname', 'CN=Disposable', '-validity', '1'], env=env, check=True)
    cert = subprocess.check_output(['keytool', '-exportcert', *opts], env=env)
    digest = hashlib.sha256(cert).hexdigest()
    command = [sys.executable, str(script), str(apk), str(output)]

    def reject(expected):
        run = subprocess.run(command, env=env, capture_output=True, text=True)
        if run.returncode == 0 or expected not in run.stderr or output.exists():
            raise SystemExit(f'Expected rejection without output: {expected}')

    reject('Missing signing credentials')
    env['ANDROID_KEYSTORE_BASE64'] = base64.b64encode(key.read_bytes()).decode()
    reject('Unexpected APK signer')
    with patch.dict(os.environ, env):
        sign(apk, output, digest)
    if not output.is_file():
        raise SystemExit('Missing verified output')
    print('Missing key, wrong signer and successful re-signing checks passed.')
