"""Read-only Play Console check against the first SolarLocal bundle."""
from http.client import HTTPException, HTTPSConnection
import json
import os
import sys

CERT = 'e538a19e7776ff520b6aeb4df47acce582f86ab07e78a1ce096641c8202367fa'
PATH = '/androidpublisher/v3/applications/de.klerx.solarlocal/generatedApks/11'


def matches(group):
    if not isinstance(group, dict) or str(group.get('certificateSha256Hash')).lower() != CERT:
        return False
    for field in ('generatedSplitApks', 'generatedStandaloneApks'):
        items = group.get(field)
        if isinstance(items, list) and any(isinstance(i, dict) and i for i in items):
            return True
    universal = group.get('generatedUniversalApk')
    return isinstance(universal, dict) and bool(universal)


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
    if not isinstance(groups, list) or not any(map(matches, groups)):
        print('No generated APKs with the expected production certificate.')
        return 1
    print('SolarLocal version code 11: read access and production certificate confirmed.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
