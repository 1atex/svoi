import base64
import hashlib
import importlib.util
import json
import tempfile
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location('release_matrix', Path(__file__).parents[1] / 'release_matrix.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

class ReleaseMatrixTests(unittest.TestCase):
    def releases(self):
        result = []
        for _, prefix, _, packages in m.PLATFORMS:
            version = '0.1.0-preview.15'
            tag = prefix + 'v' + version
            assets = []
            for _, template in packages:
                name = template.format(v=version)
                assets.append(dict(name=name, state="uploaded", size=1, digest='sha256:' + 'a' * 64, browser_download_url=m.BASE + 'download/' + tag + '/' + name))
            result.append(dict(tag_name=tag, draft=False, html_url=m.BASE + 'tag/' + tag, assets=assets))
        return result

    def test_artifacts_after_transfer(self):
        for platform, prefix, _, templates in m.PLATFORMS:
            if platform not in ('windows', 'linux'):
                continue
            with self.subTest(platform=platform), tempfile.TemporaryDirectory() as temp:
                path = Path(temp)
                tag = prefix + 'v1.2.3'
                names = [pattern.format(v='1.2.3') for _, pattern in templates]
                for name in names:
                    (path / name).write_bytes(b'test')
                    digest = hashlib.sha256(b'test').hexdigest()
                    (path / (name + '.sha256')).write_text(digest + '  ' + name)
                if platform == 'windows':
                    payload = dict(version='1.2.3', asset=names[0], size=4, sha256=digest, platform='windows-x64')
                    manifest = path / 'SVOI-1.2.3-windows-x64-update.json'
                    manifest.write_text(json.dumps(dict(
                        payload=base64.b64encode(json.dumps(payload).encode()).decode(),
                        signature=base64.b64encode(bytes(64)).decode())))
                m.verify_desktop(path, tag)
                with self.assertRaises(ValueError):
                    m.verify_desktop(path, tag + '-rc.1')
                (path / names[0]).write_bytes(b'changed')
                with self.assertRaisesRegex(ValueError, 'Checksum mismatch'):
                    m.verify_desktop(path, tag)
                (path / 'unexpected').touch()
                with self.assertRaisesRegex(ValueError, 'unexpected'):
                    m.verify_desktop(path, tag)

    def test_numeric_order(self):
        self.assertGreater(m.version_key('0.1.0-preview.15'), m.version_key('0.1.0-preview.9'))
        self.assertGreater(m.version_key('0.1.0'), m.version_key('0.1.0-rc.99'))

    def test_render_preserves_surroundings(self):
        old = 'before\n\n| Платформа | Версия | Загрузка |\n| old | old | old |\n\nafter\n'
        new = m.render(old, m.matrix(self.releases()))
        self.assertTrue(new.startswith('before\n\n'))
        self.assertTrue(new.endswith('\n\nafter\n'))
        self.assertEqual(len(m.matrix(self.releases())), 5)

    def test_bad_assets_fail(self):
        for field, value in [('state', 'starter'), ('size', 0), ('size', True), ('digest', None), ('browser_download_url', 'https://evil.test/file')]:
            with self.subTest(field=field, value=value):
                releases = self.releases()
                releases[0]['assets'][0][field] = value
                with self.assertRaises(ValueError):
                    m.matrix(releases)

    def test_incomplete_latest_fails(self):
        releases = self.releases()
        releases[0]['assets'].pop()
        with self.assertRaises(ValueError):
            m.matrix(releases)

    def test_drafts_excluded(self):
        releases = self.releases()
        releases[0]['draft'] = True
        with self.assertRaises(ValueError):
            m.matrix(releases)

if __name__ == '__main__':
    unittest.main()
