import argparse
import difflib
import json
from pathlib import Path
import re
from urllib.request import Request, urlopen

BASE = 'https://github.com/1atex/svoi/releases/'
PLATFORMS = [
    ('windows', '', 'Windows 10/11 · x64', [('Установщик', 'SVOI-{v}-windows-x64-setup.exe'), ('Portable ZIP', 'SVOI-{v}-windows-x64.zip')]),
    ('android', 'android-', 'Android 8+', [('APK для телефонов ARM64', 'SVOI-Android-{v}-arm64.apk'), ('APK x86_64', 'SVOI-Android-{v}-x64.apk')]),
    ('linux', 'linux-', 'Linux · x64', [('DEB', 'SVOI-{v}-linux-amd64.deb'), ('Архив tar.gz', 'SVOI-{v}-linux-x64.tar.gz')]),
    ('macos', 'macos-', 'macOS · Apple Silicon', [('DMG', 'SVOI-{v}-macos-arm64.dmg')]),
    ('ios', 'ios-', 'iOS 16+ · arm64', [('IPA для самостоятельной подписи', 'SVOI-{v}-ios-arm64-unsigned.ipa'), ('Исходники для Mac', 'SVOI-{v}-ios-source.zip')]),
]

def version_key(version):
    match = re.fullmatch(r'(\d+)\.(\d+)\.(\d+)(?:-(prebeta|preview|beta|rc)\.(\d+))?', version)
    if not match:
        raise ValueError('Unsupported version: ' + version)
    major, minor, patch, stage, number = match.groups()
    return (int(major), int(minor), int(patch), {'prebeta': 0, 'preview': 1, 'beta': 2, 'rc': 3, None: 4}[stage], int(number or 0))

def matrix(releases):
    result = []
    for platform, prefix, label, packages in PLATFORMS:
        candidates = []
        for release in releases:
            tag = release.get('tag_name', '')
            if release.get('draft') or not tag.startswith(prefix + 'v'):
                continue
            version = tag[len(prefix) + 1:]
            key = version_key(version)
            candidates.append((key, release, version))
        if not candidates:
            raise ValueError('Missing platform: ' + platform)
        _, release, version = max(candidates, key=lambda item: item[0])
        tag = release['tag_name']
        if release.get('html_url') != BASE + 'tag/' + tag:
            raise ValueError('Unsafe release URL')
        assets = release.get('assets', [])
        names = [a['name'] for a in assets]
        if len(set(names)) != len(names):
            raise ValueError('Duplicate asset')
        selected = []
        for title, template in packages:
            name = template.format(v=version)
            matches = [a for a in assets if a['name'] == name]
            if len(matches) != 1:
                raise ValueError('Incomplete latest release: ' + tag + ' ' + name)
            asset = matches[0]
            if type(asset.get('size')) is not int or asset['size'] <= 0:
                raise ValueError('Invalid asset size')
            if not re.fullmatch(r'sha256:[0-9a-f]{64}', asset.get('digest') or ''):
                raise ValueError('Missing SHA256 digest')
            if asset.get('browser_download_url') != BASE + 'download/' + tag + '/' + name:
                raise ValueError('Unsafe asset URL')
            selected.append(dict(label=title, name=name, url=asset['browser_download_url'], size=asset['size'], sha256=asset['digest'][7:]))
        result.append(dict(platform=platform, label=label, version=version, tag=tag, url=release['html_url'], assets=selected))
    return result

def render(readme, entries):
    rows = ['| Платформа | Версия | Загрузка |', '| :--- | :--- | :--- |']
    for entry in entries:
        version = entry['version']
        match = re.fullmatch(r'0\.1\.0-preview\.(\d+)', version)
        title = 'Preview ' + match[1] if match else version.replace('-rc.', ' RC')
        links = ' · '.join(f"[{a['label']}]({a['url']})" for a in entry['assets'])
        rows.append(f"| {entry['label']} | [{title}]({entry['url']}) | {links} |")
    pattern = r'(?m)^\| Платформа \|[^\n]*\n(?:[^\n]+\n?)*?(?=\n\s*\n|\Z)'
    updated, count = re.subn(pattern, '\n'.join(rows), readme)
    if count != 1:
        raise ValueError('Expected exactly one download table')
    return updated

def fetch():
    releases = []
    for page in range(1, 101):
        request = Request(f'https://api.github.com/repos/1atex/svoi/releases?per_page=100&page={page}', headers={'Accept': 'application/vnd.github+json', 'User-Agent': 'svoi-release-matrix'})
        with urlopen(request, timeout=30) as response:
            batch = json.load(response)
        releases.extend(batch)
        if len(batch) < 100:
            return releases
    raise ValueError('Release pagination limit exceeded')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--releases', type=Path)
    parser.add_argument('--readme', type=Path, default=Path('README.md'))
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    releases = json.loads(args.releases.read_text(encoding='utf-8')) if args.releases else fetch()
    entries = matrix(releases)
    original = args.readme.read_text(encoding='utf-8')
    updated = render(original, entries)
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / 'releases.json').write_text(json.dumps(entries, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    (args.output / 'README.md').write_text(updated, encoding='utf-8')
    patch = ''.join(difflib.unified_diff(original.splitlines(True), updated.splitlines(True), fromfile='a/README.md', tofile='b/README.md'))
    (args.output / 'README.patch').write_text(patch, encoding='utf-8')

if __name__ == '__main__':
    main()
