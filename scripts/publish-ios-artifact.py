import base64
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import time
import zipfile


def github(*args):
    return subprocess.check_output(['gh', *args], text=True)


def api(path):
    return json.loads(github('api', 'repos/1atex/svoi/' + path))


def require(ok, message):
    if not ok:
        raise SystemExit(message)


run_id = os.environ['SVOI_IOS_RUN_ID']
require(run_id.isdigit(), 'Invalid build ID')
run = api('actions/runs/' + run_id)
if sys.argv[1] == '--await-checks':
    deadline = time.monotonic() + 2700
    while run['status'] != 'completed':
        require(run['path'] == '.github/workflows/ios.yml' and run['head_branch'] == 'ios-preview', 'Unexpected workflow')
        require(time.monotonic() < deadline, 'iPhone checks still running')
        time.sleep(20)
        run = api('actions/runs/' + run_id)
sha = run['head_sha']
require(run['status'] == 'completed' and run['conclusion'] == 'success'
        and run['event'] == 'push' and run['path'] == '.github/workflows/ios.yml'
        and run['head_repository']['full_name'] == '1atex/svoi'
        and run['head_branch'] == 'ios-preview'
        and sha == api('git/ref/heads/ios-preview')['object']['sha'], 'Unexpected build')
jobs = api(f'actions/runs/{run_id}/jobs?per_page=100')['jobs']
for name in ['interface (compact)', 'interface (pro)', 'ios']:
    require(any(j['name'] == name and j['conclusion'] == 'success' for j in jobs), name)
config = json.loads(base64.b64decode(api('contents/config/ios-release.json?ref=' + sha)['content']))
version = config['version']
require(re.fullmatch(r'\d+\.\d+\.\d+-preview\.\d+', version), 'Invalid version')
tag = 'ios-v' + version
notes = Path('docs/IOS-RELEASE-NOTES.md')
require(notes.read_text(encoding='utf-8').splitlines()[0] == '# SVOI iOS ' + version, 'Check release notes')


def check_tag():
    refs = [r['object'] for r in api('git/matching-refs/tags/' + tag) if r['ref'] == 'refs/tags/' + tag]
    require(not refs or (len(refs) == 1 and refs[0]['type'] == 'commit' and refs[0]['sha'] == sha),
            'Tag points to different build')
    return bool(refs)


tag_exists = check_tag()
require(not any(r['tag_name'] == tag for r in api('releases?per_page=100')), 'Existing release or draft')
print('Verified build', sha, version)
if sys.argv[1] in ('--validate-only', '--await-checks'):
    sys.exit(0)

directory = Path(sys.argv[1])
if (directory / tag).is_dir():
    directory = directory / tag
files = {}
for suffix in ['ios-arm64-unsigned.ipa', 'ios-source.zip']:
    package = directory / f'SVOI-{version}-{suffix}'
    sidecar = directory / (package.name + '.sha256')
    for path in [package, sidecar]:
        files[path.name] = 'sha256:' + hashlib.sha256(path.read_bytes()).hexdigest()
    require(sidecar.read_text().split() == [files[package.name][7:], package.name], package.name)
    with zipfile.ZipFile(package) as archive:
        require(archive.testzip() is None, 'Corrupt archive')
        require(not any(name.lower().endswith(('.mobileprovision', '.p12', '.pfx', '.key'))
                        for name in archive.namelist()), 'Unexpected signing material')
        if package.suffix == '.ipa':
            for folder in ['Payload/SVOI.app/', 'Payload/SVOI.app/PlugIns/PacketTunnel.appex/']:
                info = plistlib.loads(archive.read(folder + 'Info.plist'))
                require(str(info['CFBundleVersion']) == str(config['build'])
                        and info['CFBundleShortVersionString'] == version.split('-')[0]
                        and archive.getinfo(folder + info['CFBundleExecutable']).file_size > 0, folder)
        else:
            require(json.loads(archive.read('SVOI-iOS/config/ios-release.json')) == config, 'Wrong source')

github('release', 'create', tag, '--target', sha, '--title', 'SVOI iOS ' + version,
       '--notes-file', str(notes), '--draft', '--prerelease', '--latest=false',
       *(['--verify-tag'] if tag_exists else []), *(str(directory / name) for name in files))
drafts = [r for r in api('releases?per_page=100') if r['tag_name'] == tag]
require(len(drafts) == 1 and drafts[0]['draft'] and drafts[0]['target_commitish'] == sha, 'Unexpected draft')
endpoint = 'releases/' + str(drafts[0]['id'])
assets = api(endpoint + '/assets')
require({a['name']: a['digest'] for a in assets} == files, 'Asset mismatch')
require(api('git/ref/heads/ios-preview')['object']['sha'] == sha, 'Source changed during upload')
require(check_tag() or not tag_exists, 'Missing tag')
release = json.loads(github('api', '--method', 'PATCH', 'repos/1atex/svoi/' + endpoint,
                            '-F', 'draft=false', '-F', 'prerelease=true', '-f', 'make_latest=false'))
print(release['html_url'])
