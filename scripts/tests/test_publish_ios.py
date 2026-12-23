import base64
import json
from pathlib import Path
import runpy
import sys
import unittest
from unittest.mock import patch


class PublishIOSTests(unittest.TestCase):
    def setUp(self):
        self.publisher = Path(__file__).parents[1] / 'publish-ios-artifact.py'
        version = Path('docs/IOS-RELEASE-NOTES.md').read_text(encoding='utf-8').splitlines()[0].split()[-1]
        self.tag = 'ios-v' + version
        self.sha = 'a' * 40
        self.jobs = [dict(name=name, conclusion='success') for name in ('ios', 'interface (compact)', 'interface (pro)')]
        self.tag_ref = {'ref': 'refs/tags/' + self.tag, 'object': {'type': 'commit', 'sha': self.sha}}
        self.api = {
            'actions/runs/42': dict(status='completed', conclusion='success', event='push', head_branch='ios-preview',
                                    head_sha=self.sha, head_repository=dict(full_name='1atex/svoi'), path='.github/workflows/ios.yml'),
            'git/ref/heads/ios-preview': {'object': {'sha': self.sha}},
            'actions/runs/42/jobs?per_page=100': {'jobs': self.jobs},
            'contents/config/ios-release.json?ref=' + self.sha: {
                'content': base64.b64encode(json.dumps(dict(version=version)).encode()).decode()},
            'git/matching-refs/tags/' + self.tag: [self.tag_ref],
            'releases?per_page=100': []
        }

    def validate(self, expected):
        def read_only(command, **kwargs):
            self.assertEqual(command[:2], ['gh', 'api'])
            return json.dumps(self.api[command[2].removeprefix('repos/1atex/svoi/')])
        with patch.dict('os.environ', SVOI_IOS_RUN_ID='42'), patch.object(sys, 'argv', [str(self.publisher), '--validate-only']), \
                patch('subprocess.check_output', side_effect=read_only), self.assertRaises(SystemExit) as result:
            runpy.run_path(str(self.publisher))
        self.assertEqual(result.exception.code, expected)

    def test_exact_commit_or_no_tag(self):
        self.validate(0)
        self.tag_ref['ref'] += '0'
        self.validate(0)

    def test_other_commit_is_rejected(self):
        self.tag_ref['object']['sha'] = 'b' * 40
        self.validate('Tag points to different build')

    def test_release_and_draft_are_rejected(self):
        for draft in (True, False):
            self.api['releases?per_page=100'] = [dict(tag_name=self.tag, draft=draft)]
            self.validate('Existing release or draft')

    def test_prepared_tag_never_bypasses_checks(self):
        for job in self.jobs:
            job['conclusion'] = 'cancelled'
            self.validate(job['name'])
            job['conclusion'] = 'success'
        self.api['git/ref/heads/ios-preview']['object']['sha'] = 'b' * 40
        self.validate('Unexpected build')
