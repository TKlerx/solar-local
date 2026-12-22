"""Replace the validation signature and expose only a verified APK."""

import base64
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile


RELEASE_CERT = 'e538a19e7776ff520b6aeb4df47acce582f86ab07e78a1ce096641c8202367fa'
DEV_CERT = 'f9ed5114e20ca7267d7b4944726eac09b64762eb29e20a55f210c931e42f6f2d'


def sign(source, output, expected=RELEASE_CERT):
    encoded = os.environ.pop('ANDROID_KEYSTORE_BASE64', '')
    password = os.environ.pop('ANDROID_KEYSTORE_PASSWORD', '')
    if not encoded or not password:
        raise SystemExit('Missing signing credentials')
    if output.exists():
        raise SystemExit('Refusing to overwrite an existing APK')
    jar = Path(os.environ['ANDROID_HOME']) / 'build-tools/36.0.0/lib/apksigner.jar'
    signer = ['java', '-jar', str(jar)]
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        key = Path(tmp) / 'release.p12'
        signed = Path(tmp) / 'signed.apk'
        key.write_bytes(base64.b64decode(encoded, validate=True))
        subprocess.run([
            *signer, 'sign', '--ks', str(key), '--ks-type', 'PKCS12',
            '--ks-key-alias', 'solar-local', '--ks-pass', 'stdin',
            '--v4-signing-enabled', 'false', '--out', str(signed), str(source),
        ], input=password + '\n', text=True, check=True)
        key.unlink()
        report = subprocess.check_output(
            [*signer, 'verify', '--print-certs', str(signed)], text=True,
        )
        fingerprints = re.findall(r'^Signer #\d+ certificate SHA-256 digest: (\w+)',
                                  report, re.MULTILINE)
        if fingerprints != [expected]:
            raise SystemExit('Unexpected APK signer')
        print(f'Verified signing certificate SHA-256: {expected}')
        signed.rename(output)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--dev', action='store_true')
    args = parser.parse_args()
    sign(args.source, args.output, DEV_CERT if args.dev else RELEASE_CERT)
