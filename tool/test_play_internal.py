import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock, patch

import play_internal as play


class InternalTest(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.bundle = Path(folder.name) / 'candidate.aab'
        self.bundle.write_bytes(b'fixture')
        self.sha = 'a' * 40
        self.upload = {'versionCode': 21, 'sha256': hashlib.sha256(b'fixture').hexdigest()}
        self.track = {'track': 'internal', 'releases': []}
        self.api = Mock(side_effect=self.reply)
        self.committed = False
        self.hide_commit = False

        self.enterContext(patch.dict(play.os.environ, GITHUB_REPOSITORY='owner/repo', GH_TOKEN='fixture'))
        self.head = self.enterContext(patch('subprocess.check_output', return_value=self.sha + '\n'))

    def test_matching_unconfirmed_release_fails_allocation(self):
        for release in [{'status': 'draft', 'versionCodes': ['21']}, {'status': 'completed'},
                        *({'status': 'completed', 'versionCodes': codes} for codes in
                          ([], '21', [21], ['0'], ['2100000001'], ['21', 'bad']))]:
            with self.subTest(release=release):
                self.track['releases'] = [dict(release, name=self.sha)]
                with self.assertRaisesRegex(RuntimeError, 'status|versionCodes'):
                    play.allocate(self.api, self.sha, 11)
                self.api.assert_called_with('DELETE', '/edit')

    def test_dev_moves_during_upload_discards_edit(self):
        def move(method, path, body=None):
            if 'uploadType' in path:
                self.head.return_value = 'b' * 40 + '\n'
            return self.reply(method, path, body)
        self.api.side_effect = move
        with self.assertRaisesRegex(RuntimeError, 'dev has moved'):
            self.publish()
        self.assertFalse(self.committed)
        self.api.assert_called_with('DELETE', '/edit')
        self.assertIn('repos/owner/repo/branches/dev', self.head.call_args.args[0])

    def reply(self, method, path, body=None):
        if path == '' and method == 'POST':
            return {'id': 'edit'}
        if path == '/edit/tracks':
            return {'tracks': [self.track, {'track': 'beta', 'releases': [{'versionCodes': ['18']}]}]}
        if method == 'GET' and path == '/edit/bundles':
            return {'bundles': [{'versionCode': 20}]}
        if path == '/edit/apks':
            return {'apks': [{'versionCode': 19}]}
        if path == '/edit/bundles?uploadType=media':
            self.assertEqual(body, self.bundle)
            return self.upload
        if path == '/edit/tracks/internal' and method == 'PUT':
            self.pending = body
            return body
        if path == '/edit:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW':
            self.committed = True
            if not self.hide_commit:
                self.track = self.pending
            return {'id': 'edit'}
        if path == '/edit' and method == 'DELETE':
            return None
        self.fail((method, path))

    def publish(self, code=21):
        play.publish(self.api, self.sha, code, self.bundle)

    def test_allocate_and_publish_only_internal(self):
        self.assertEqual(play.allocate(self.api, self.sha, 11), 21)
        self.publish()
        self.assertTrue(self.committed)
        release, = self.track['releases']
        self.assertEqual(release['versionCodes'], ['21'])
        self.assertEqual({n['language'] for n in release['releaseNotes']}, {'de-DE', 'en-US'})
        self.assertEqual(play.allocate(self.api, self.sha, 11), 0)
        self.assertEqual(sum('uploadType' in c.args[1] for c in self.api.call_args_list), 1)

    def test_stale_code_and_upload_mismatch_never_commit(self):
        with self.assertRaises(RuntimeError):
            self.publish(20)
        self.assertFalse(any('uploadType' in c.args[1] for c in self.api.call_args_list))
        self.upload['sha256'] = '0' * 64
        with self.assertRaises(RuntimeError):
            self.publish()
        self.api.assert_called_with('DELETE', '/edit')
        self.assertFalse(self.committed)

    def test_unknown_commit_is_not_replayed(self):
        def interrupt(method, path, body=None):
            if ':commit' in path:
                raise TimeoutError()
            return self.reply(method, path, body)
        self.api.side_effect = interrupt
        with self.assertRaises(TimeoutError):
            self.publish()
        self.assertEqual(sum(':commit' in c.args[1] for c in self.api.call_args_list), 1)
        self.assertIn(':commit', self.api.call_args.args[1])

    def test_missing_post_commit_release_fails(self):
        self.hide_commit = True
        with self.assertRaises(RuntimeError):
            self.publish()
        self.assertTrue(self.committed)

    def test_existing_edit_review_conflict_is_never_overridden(self):
        def conflict(method, path, body=None):
            if ':commit' in path:
                self.assertEqual(path, '/edit:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW')
                raise RuntimeError('HTTP 409')
            return self.reply(method, path, body)
        self.api.side_effect = conflict
        with self.assertRaisesRegex(RuntimeError, '409'):
            self.publish()
        self.assertFalse(self.committed)

    def test_code_respects_source_and_other_tracks(self):
        self.track['releases'] = [{'versionCodes': ['24', '37']}]
        self.assertEqual(play.allocate(self.api, self.sha, 11), 38)
        self.assertEqual(play.allocate(self.api, self.sha, 51), 51)
        self.track['releases'] = [{'versionCodes': ['2100000000']}]
        with self.assertRaises(SystemExit):
            play.allocate(self.api, self.sha, 11)
        self.api.assert_called_with('DELETE', '/edit')


if __name__ == '__main__':
    unittest.main()
