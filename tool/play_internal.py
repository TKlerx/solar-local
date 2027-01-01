"""Google Play edits for SolarLocal's internal track only. Never retry a write."""
import argparse
from contextlib import contextmanager
import hashlib
from http.client import HTTPSConnection
import json
import os
from pathlib import Path
import re
import subprocess

from play_bundle import next_code

BASE = '/androidpublisher/v3/applications/de.klerx.solarlocal/edits'


def request(method, path, body=None):
    headers = {'Authorization': 'Bearer ' + os.environ['PLAY_ACCESS_TOKEN']}
    target = BASE + path
    if isinstance(body, Path):
        target = '/upload' + target
        headers['Content-Type'] = 'application/octet-stream'
        payload = body.read_bytes()
    else:
        headers['Content-Type'] = 'application/json'
        payload = json.dumps(body).encode() if body is not None else None
    client = HTTPSConnection('androidpublisher.googleapis.com', timeout=180)
    try:
        client.request(method, target, payload, headers)
        response = client.getresponse()
        if response.status not in (200, 204):
            raise RuntimeError(f'Play {method} failed: HTTP {response.status}')
        if method == 'DELETE':
            return None
        return json.loads(response.read())
    finally:
        client.close()


@contextmanager
def edit(api):
    edit_id = api('POST', '', {})['id']
    if not re.fullmatch(r'[A-Za-z0-9_-]+', edit_id):
        raise RuntimeError('Invalid Play edit ID')
    root = '/' + edit_id
    attempted = False

    def commit():
        nonlocal attempted
        # A timeout here may mean Play already committed. Never delete or replay it.
        attempted = True
        api('POST', root + ':commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW')

    try:
        yield root, commit
    finally:
        if not attempted:
            api('DELETE', root)


def releases(api, root):
    tracks = api('GET', root + '/tracks')['tracks']
    result = {t['track']: t.get('releases', []) for t in tracks}
    if 'internal' not in result:
        raise RuntimeError('Missing internal track')
    return result


def highest(api, root, tracks):
    codes = [int(code) for items in tracks.values() for release in items
             for code in release.get('versionCodes', [])]
    for kind in ('bundles', 'apks'):
        listing = api('GET', root + '/' + kind)
        codes.extend(int(item['versionCode']) for item in listing.get(kind, []))
    if not codes:
        raise RuntimeError('Refusing to guess an initial version code')
    return max(codes)


def allocate(api, sha, minimum):
    with edit(api) as (root, _):
        tracks = releases(api, root)
        matches = [r for r in tracks['internal'] if r.get('name') == sha]
        for release in matches:
            if release.get('status') != 'completed':
                raise RuntimeError('Matching internal release has unexpected status; inspect Play Console')
            codes = release.get('versionCodes')
            if not isinstance(codes, list) or not codes or not all(
                isinstance(code, str) and re.fullmatch(r'[1-9][0-9]{0,9}', code)
                and int(code) <= 2_100_000_000 for code in codes
            ):
                raise RuntimeError('Matching internal release has invalid versionCodes; inspect Play Console')
        if matches:
            return 0
        return next_code(minimum, highest(api, root, tracks))


def publish(api, sha, code, bundle):
    release = {'name': sha, 'status': 'completed', 'versionCodes': [str(code)],
               'releaseNotes': [
                   {'language': 'de-DE', 'text': f'Interner Test {code} ({sha[:8]}). Bitte prüfe Live-Werte und Verlauf nach einem Neustart.'},
                   {'language': 'en-US', 'text': f'Internal test {code} ({sha[:8]}). Please check live readings and history after restarting.'}]}
    with edit(api) as (root, commit):
        tracks = releases(api, root)
        if any(r.get('name') == sha for r in tracks['internal']):
            raise RuntimeError('Revision already on internal track')
        if code <= highest(api, root, tracks):
            raise RuntimeError('Version code is no longer available')
        digest = hashlib.sha256(bundle.read_bytes()).hexdigest()
        uploaded = api('POST', root + '/bundles?uploadType=media', bundle)
        if uploaded['versionCode'] != code or uploaded['sha256'].lower() != digest:
            raise RuntimeError('Play upload version or SHA-256 mismatch')
        api('PUT', root + '/tracks/internal', {'track': 'internal', 'releases': [release]})
        head = subprocess.check_output(
            ['gh', 'api', f"repos/{os.environ['GITHUB_REPOSITORY']}/branches/dev", '--jq', '.commit.sha'],
            env={'PATH': os.environ['PATH'], 'HOME': str(Path.home()),
                 'GH_TOKEN': os.environ['GH_TOKEN']},
            text=True, timeout=30)
        if head.strip() != sha:
            raise RuntimeError('dev has moved; discarding Play edit')
        print(f'Committing internal {code} at {sha}; check Play before any retry.', flush=True)
        commit()
    with edit(api) as (root, _):
        if not any(all(r.get(k) == release[k] for k in ('name', 'status', 'versionCodes'))
                   for r in releases(api, root)['internal']):
            raise RuntimeError('Commit not confirmed; inspect Play Console before retrying')
    print(f'Confirmed internal version {code}, SHA-256 {digest}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['allocate', 'publish'])
    args = parser.parse_args()
    sha = os.environ['GITHUB_SHA']
    if not re.fullmatch('[a-f0-9]{40}', sha) or os.environ['GITHUB_REF'] != 'refs/heads/dev':
        raise SystemExit('Expected dev revision')
    if args.action == 'allocate':
        version = re.search(r'^version:\s*[\d.]+\+(\d+)\s*$', Path('pubspec.yaml').read_text(), re.M)
        code = allocate(request, sha, int(version[1]))
        with open(os.environ['GITHUB_OUTPUT'], 'a') as out:
            print(f'code={code}', file=out)
    else:
        publish(request, sha, int(os.environ['PLAY_CODE']), Path('signed.aab'))
