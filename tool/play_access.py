"""Read-only Play Console check against the first SolarLocal bundle."""
import base64
from http.client import HTTPException, HTTPSConnection
import json
import os
import re
import sys

CERT = 'e538a19e7776ff520b6aeb4df47acce582f86ab07e78a1ce096641c8202367fa'
PATH = '/androidpublisher/v3/applications/de.klerx.solarlocal/generatedApks/11'


def fingerprint(value):
    # Never echo arbitrary API strings into Actions logs.
    if not isinstance(value, str):
        return 'missing', '-'
    if re.fullmatch(r'[0-9a-fA-F]{64}', value):
        return 'hex', value.lower()
    if re.fullmatch(r'(?:[0-9a-fA-F]{2}:){31}[0-9a-fA-F]{2}', value):
        return 'colon-hex', value.replace(':', '').lower()
    if re.fullmatch(r'[A-Za-z0-9+/_-]{43}=?', value):
        url = '-' in value or '_' in value
        padded = value.rstrip('=') + '='
        digest = base64.urlsafe_b64decode(padded)
        encode = base64.urlsafe_b64encode if url else base64.b64encode
        if encode(digest).decode() == padded:
            return ('base64url' if url else 'base64'), digest.hex()
    return 'invalid', '-'


def count_apks(items):
    if not isinstance(items, list):
        return 0
    return sum(1 for item in items if isinstance(item, dict) and item)


def main():
    token = os.environ.get('PLAY_ACCESS_TOKEN')
    if not token:
        print('Missing Play access token.')
        return 1
    client = HTTPSConnection('androidpublisher.googleapis.com', timeout=30)
    try:
        client.request('GET', PATH, headers={'Authorization': 'Bearer ' + token})
        response = client.getresponse()
        if response.status != 200:
            print(f'Play generatedApks.list returned HTTP {response.status}.')
            return 1
        data = json.loads(response.read())
    except (OSError, HTTPException, ValueError):
        print('Failed to retrieve valid Play metadata.')
        return 1
    finally:
        client.close()
    groups = data.get('generatedApks') if isinstance(data, dict) else None
    if not isinstance(groups, list):
        print('Missing or malformed generatedApks list.')
        return 1
    print(f'groups={len(groups)} expected_sha256={CERT}')
    matched = verified = False
    for index, group in enumerate(groups):
        if not isinstance(group, dict):
            print(f'group={index} malformed')
            continue
        fmt, digest = fingerprint(group.get('certificateSha256Hash'))
        split = count_apks(group.get('generatedSplitApks'))
        standalone = count_apks(group.get('generatedStandaloneApks'))
        universal = count_apks([group.get('generatedUniversalApk')])
        print(f'group={index} format={fmt} sha256={digest} split={split} '
              f'standalone={standalone} universal={universal}')
        if digest == CERT:
            matched = True
            verified |= split + standalone + universal > 0
    if not verified:
        print('Matching certificate but no APKs.' if matched else 'Found no matching certificate.')
        return 1
    print('SolarLocal version code 11: read access and production certificate confirmed.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
