"""Exercise AAB re-signing with a disposable key. No Play API or real key needed."""
import base64
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from unittest.mock import patch

from play_sign import sign


def check(bundle, tool, code):
    with tempfile.TemporaryDirectory() as tmp:
        key = Path(tmp) / 'test.p12'
        output = Path(tmp) / 'test.aab'
        options = ['-storetype', 'PKCS12', '-keystore', str(key), '-alias', 'solar-local-upload',
                   '-storepass', 'disposable']
        subprocess.run(['keytool', '-genkeypair', *options, '-keyalg', 'RSA', '-validity', '2',
                        '-dname', 'CN=Disposable'], check=True)
        public = subprocess.check_output(['keytool', '-exportcert', *options])
        credentials = {'PLAY_UPLOAD_KEYSTORE_BASE64': base64.b64encode(key.read_bytes()).decode(),
                       'PLAY_UPLOAD_PASSWORD': 'disposable'}
        with patch.dict(os.environ, credentials):
            try:
                sign(bundle, output, tool, code)
            except SystemExit as error:
                if 'does not match Play Console' not in str(error):
                    raise
            else:
                raise AssertionError('Accepted a non-upload key')
            assert not output.exists()
        with patch.dict(os.environ, credentials):
            sign(bundle, output, tool, code, hashlib.sha256(public).hexdigest())
            assert output.is_file()


if __name__ == '__main__':
    check(Path(sys.argv[1]), Path(sys.argv[2]), int(sys.argv[3]))
