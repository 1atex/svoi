import importlib.util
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
                assets.append(dict(name=name, size=1, digest='sha256:' + 'a' * 64, browser_download_url=m.BASE + 'download/' + tag + '/' + name))
            result.append(dict(tag_name=tag, draft=False, html_url=m.BASE + 'tag/' + tag, assets=assets))
        return result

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
        for field, value in [('size', 0), ('size', True), ('digest', None), ('browser_download_url', 'https://evil.test/file')]:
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
