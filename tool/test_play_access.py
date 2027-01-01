import base64
import io
import json
import unittest
from unittest.mock import patch

import play_access


class PlayAccessTest(unittest.TestCase):
    def run_check(self, status, data):
        with patch('play_access.HTTPSConnection') as connect, patch.dict(
            'os.environ', {'PLAY_ACCESS_TOKEN': 'test-only'}
        ), patch('sys.stdout', new_callable=io.StringIO) as output:
            client = connect.return_value
            response = client.getresponse.return_value
            response.status = status
            response.read.return_value = data
            code = play_access.main()
            self.assertEqual(connect.call_args.args[0], 'androidpublisher.googleapis.com')
            client.request.assert_called_once_with(
                'GET', '/androidpublisher/v3/applications/de.klerx.solarlocal/generatedApks/11',
                headers={'Authorization': 'Bearer test-only'})
            self.assertNotIn('test-only', output.getvalue())
            self.assertNotIn('private-response', output.getvalue())
            self.log = output.getvalue()
            return code

    def test_reports_all_groups_without_download_ids(self):
        digest = bytes.fromhex(play_access.CERT)
        apk = {'downloadId': 'private-response'}
        for label, value in [('hex', digest.hex().upper()), ('colon-hex', digest.hex(':')),
                             ('base64', base64.b64encode(digest).decode()),
                             ('base64url', base64.urlsafe_b64encode(digest).decode().rstrip('='))]:
            groups = [{'certificateSha256Hash': value, 'generatedStandaloneApks': [apk]},
                      {'certificateSha256Hash': '00' * 32, 'generatedUniversalApk': apk},
                      {'certificateSha256Hash': 'private-response', 'generatedSplitApks': [apk, apk]}]
            self.assertEqual(self.run_check(200, json.dumps({'generatedApks': groups}).encode()), 0)
            for text in ('groups=3', f'format={label}', play_access.CERT, '00' * 32,
                         'standalone=1', 'universal=1', 'split=2', 'format=invalid'):
                self.assertIn(text, self.log)

    def test_distinguishes_empty_groups_missing_apks_and_wrong_signer(self):
        for groups, reason in [([], 'groups=0'),
                               ([{'certificateSha256Hash': play_access.CERT}], 'no APKs'),
                               ([{'certificateSha256Hash': '11' * 32,
                                  'generatedSplitApks': [{'variantId': 2}]}], 'no matching certificate')]:
            self.assertEqual(self.run_check(200, json.dumps({'generatedApks': groups}).encode()), 1)
            self.assertIn(reason, self.log)

    def test_requires_matching_certificate_and_apks(self):
        for cert, apks, expected in [(play_access.CERT, [{'variantId': 1}], 0),
                                     ('00' * 32, [{'variantId': 1}], 1),
                                     (play_access.CERT, [], 1)]:
            data = {'generatedApks': [{'certificateSha256Hash': cert,
                                      'generatedSplitApks': apks}]}
            self.assertEqual(self.run_check(200, json.dumps(data).encode()), expected)

    def test_errors_do_not_redirect_or_print_body(self):
        for status in (200, 302, 401, 403, 404, 429, 500):
            self.assertEqual(self.run_check(status, b'private-response'), 1)
        for data in (b'{}', b'null', b'{"generatedApks": [null]}'):
            self.assertEqual(self.run_check(200, data), 1)


if __name__ == '__main__':
    unittest.main()
