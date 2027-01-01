"""Replace a disposable AAB signature on an isolated runner, without Gradle."""
import base64
import os
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

from play_bundle import verify

UPLOAD = '9cefc32cf245718ddb6cb89cc105c4525f3cc36f9457ccb61d8acebd1bd22ca2'


def sign(candidate, output, tool, code, expected=UPLOAD):
    encoded = os.environ.pop('PLAY_UPLOAD_KEYSTORE_BASE64')
    password = os.environ.pop('PLAY_UPLOAD_PASSWORD')
    if not encoded or not password or output.exists():
        raise SystemExit('Missing signing credentials or output already exists')
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        key = Path(tmp) / 'upload.p12'
        signed = Path(tmp) / 'bundle.aab'
        with zipfile.ZipFile(candidate) as source, zipfile.ZipFile(signed, 'x') as target:
            if len(set(source.namelist())) != len(source.infolist()):
                raise SystemExit('Duplicate bundle entry')
            for entry in source.infolist():
                if not re.fullmatch(r'META-INF/(MANIFEST\.MF|[^/]+\.(SF|RSA|DSA|EC))',
                                    entry.filename, re.I):
                    target.writestr(entry, source.read(entry))
        key.write_bytes(base64.b64decode(encoded, validate=True))
        subprocess.run(['jarsigner', '-keystore', str(key), '-storetype', 'PKCS12',
                        '-storepass:env', 'PLAY_UPLOAD_PASSWORD', str(signed), 'solar-local-upload'],
                       env={**os.environ, 'PLAY_UPLOAD_PASSWORD': password}, check=True)
        key.unlink()
        version = re.search(r'^version:\s*([\d.]+)\+', Path('pubspec.yaml').read_text(), re.M)
        verify(signed.resolve(), tool.resolve(), version[1], code, expected)
        signed.rename(output)


if __name__ == '__main__':
    sign(Path('candidate/app-release.aab'), Path('signed.aab'), Path('bundletool.jar'),
         int(os.environ['PLAY_CODE']))
