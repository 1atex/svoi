import json
import os
from pathlib import Path
import subprocess
import sys
import threading
import time

root = Path(__file__).resolve().parents[1]
output = root / '.tools/ios-ui'
output.mkdir(parents=True, exist_ok=True)
subscription_only = os.environ.get('SVOI_SUBSCRIPTION_CHECK') == '1'
connection_only = os.environ.get('SVOI_CONNECTION_CHECK') == '1'
selected_tests = []
if subscription_only:
    selected_tests = ['testProviderDetailsStayOutOfServerList', 'testSubscriptionCollapseAndCancelRemoval', 'testSubscriptionRemoval']
elif connection_only:
    selected_tests = ['testQuickActions', 'testConnectionAndServerSelection', 'testConnectionDetailsAreOpenedOnDemand', 'testLargeTextAndLandscape']
test_arguments = ['-only-testing:SVOIInterfaceTests/InterfaceTests/' + name for name in selected_tests]
subprocess.run(['xcodegen', 'generate'], cwd=root / 'apple/ios-client', check=True)
runtimes = json.loads(subprocess.check_output(['xcrun', 'simctl', 'list', 'runtimes', '-j']))['runtimes']
target = os.environ.get('SVOI_TEST_RUNTIME', 'iOS')
runtime = next(item['identifier'] for item in reversed(runtimes) if item.get('isAvailable') and item['name'].startswith(target))
types = json.loads(subprocess.check_output(['xcrun', 'simctl', 'list', 'devicetypes', '-j']))['devicetypes']


def monitor_ui(name, done):
    log = output / f'{name}.log'
    last_size = None
    samples = 0
    while not done.wait(15) and samples < 2:
        size = log.stat().st_size
        if size == last_size and 'Test Case' in log.read_text(errors='replace'):
            trace = output / f'{name}-hang-{samples}.log'
            try:
                subprocess.run(['sample', 'SVOIInterfacePreview', '2', '5', '-file', str(trace)], timeout=15, check=False)
                samples += int(trace.exists())
            except subprocess.TimeoutExpired:
                pass
        last_size = size


def wait_for_boot(udid):
    subprocess.run(['xcrun', 'simctl', 'bootstatus', udid, '-b'], check=True, stdout=subprocess.DEVNULL, timeout=600)
    subprocess.run(['xcrun', 'simctl', 'status_bar', udid, 'override', '--time', '9:41', '--batteryState', 'charged', '--batteryLevel', '100'], check=True)


for name, preferred in [('compact', ['iPhone 13 mini', 'iPhone SE (3rd generation)']), ('pro', ['iPhone 17 Pro', 'iPhone 16 Pro'])]:
    if len(sys.argv) > 1 and name != sys.argv[1]:
        continue
    if target.startswith('iOS 18'):
        preferred = ['iPhone SE (3rd generation)'] if name == 'compact' else ['iPhone 16 Pro']
    device = next(item for title in preferred for item in types if item['name'] == title)
    udid = subprocess.check_output(['xcrun', 'simctl', 'create', f'SVOI-{name}', device['identifier'], runtime], text=True).strip()
    result = output / f'{name}.xcresult'
    print(f'Checking {name}: {device["name"]} on {runtime}', flush=True)
    try:
        subprocess.run(['xcrun', 'simctl', 'boot', udid], check=True)
        if '--snapshots' in sys.argv:
            with (output / f'{name}.log').open('w') as log:
                build = subprocess.run(['xcodebuild', '-project', 'apple/ios-client/SVOI.xcodeproj', '-scheme', 'SVOIInterfacePreview',
                    '-configuration', 'Debug', '-sdk', 'iphonesimulator', '-destination', f'platform=iOS Simulator,id={udid}',
                    '-derivedDataPath', str(root / '.tools/ios-ui-build'), 'CODE_SIGNING_ALLOWED=NO', 'build'], cwd=root,
                    stdout=log, stderr=subprocess.STDOUT, timeout=600)
            if build.returncode:
                print((output / f'{name}.log').read_text()[-20000:])
                raise SystemExit(build.returncode)
            app = root / '.tools/ios-ui-build/Build/Products/Debug-iphonesimulator/SVOIInterfacePreview.app'
            subprocess.run(['xcrun', 'simctl', 'bootstatus', udid, '-b'], check=True, stdout=subprocess.DEVNULL, timeout=480)
            subprocess.run(['xcrun', 'simctl', 'status_bar', udid, 'override', '--time', '9:41', '--batteryState', 'charged', '--batteryLevel', '100'], check=True)
            subprocess.run(['xcrun', 'simctl', 'install', udid, str(app)], check=True, timeout=60)
            for state, arguments in [
                ('connection', []), ('connected', ['--connected', '--many']), ('first-run', ['--empty']),
                ('tools', ['--tools']), ('settings', ['--settings']), ('large-type', ['--large-type'])
            ]:
                launch = subprocess.check_output(['xcrun', 'simctl', 'launch', '--terminate-running-process', udid, 'dev.svoi.interfacepreview', *arguments], text=True, timeout=180)
                time.sleep(10 if not arguments else 6)
                if state == 'settings':
                    pid = int(launch.rsplit(':', 1)[1])
                    subprocess.run(['sample', str(pid), '2', '5', '-file', str(output / 'settings-sample.log')], check=False, timeout=45)
                subprocess.run(['xcrun', 'simctl', 'io', udid, 'screenshot', str(output / f'{name}-{state}.png')], check=True, timeout=30)
                small = output / 'review'
                small.mkdir(exist_ok=True)
                subprocess.run(['sips', '-Z', '1000', str(output / f'{name}-{state}.png'), '--out',
                                str(small / f'{name}-{state}.png')], check=True, stdout=subprocess.DEVNULL)
            continue
        with (output / f'{name}.log').open('w') as log:
            build = subprocess.run(['xcodebuild', '-project', 'apple/ios-client/SVOI.xcodeproj', '-scheme', 'SVOIInterfacePreview',
                '-sdk', 'iphonesimulator', '-destination', f'platform=iOS Simulator,id={udid}',
                '-derivedDataPath', str(root / '.tools/ios-ui-build'), 'CODE_SIGNING_ALLOWED=NO', 'build-for-testing'],
                cwd=root, stdout=log, stderr=subprocess.STDOUT, timeout=600)
        if build.returncode:
            print((output / f'{name}.log').read_text()[-20000:])
            raise SystemExit(build.returncode)
        wait_for_boot(udid)
        print(f"Starting XCTest on {name}", flush=True)
        done = threading.Event()
        threading.Thread(target=monitor_ui, args=(name, done), daemon=True).start()
        try:
            with (output / f'{name}.log').open('a') as log:
                test = subprocess.run(['xcodebuild', '-project', 'apple/ios-client/SVOI.xcodeproj', '-scheme', 'SVOIInterfacePreview',
                    '-sdk', 'iphonesimulator', '-destination', f'platform=iOS Simulator,id={udid}',
                    '-derivedDataPath', str(root / '.tools/ios-ui-build'), '-resultBundlePath', str(result),
                    '-parallel-testing-enabled', 'NO', '-test-timeouts-enabled', 'YES',
                    '-default-test-execution-time-allowance', '90', '-maximum-test-execution-time-allowance', '180',
                    'CODE_SIGNING_ALLOWED=NO', 'test-without-building'] +
                    test_arguments,
                    cwd=root, stdout=log, stderr=subprocess.STDOUT, timeout=1200)
        except subprocess.TimeoutExpired:
            transcript = (output / f'{name}.log').read_text()
            print('\n'.join(line for line in transcript.splitlines() if 'Test Case' in line or 'error:' in line or 'Executed ' in line), flush=True)
            print(transcript[-3000:], flush=True)
            raise
        finally:
            done.set()
        if result.exists():
            subprocess.run(['xcrun', 'xcresulttool', 'export', 'attachments', '--path', str(result), '--output-path', str(output / name)], check=True)
        transcript = (output / f'{name}.log').read_text()
        print('\n'.join(line for line in transcript.splitlines() if 'Test Case' in line or 'error:' in line or 'Executed ' in line), flush=True)
        if test.returncode:
            print(transcript[-20000:])
            raise SystemExit(test.returncode)
    finally:
        try:
            subprocess.run(['xcrun', 'simctl', 'io', udid, 'screenshot', str(output / f'{name}-last-screen.png')], check=False, timeout=90)
        except subprocess.TimeoutExpired:
            print('Diagnostic screenshot timed out', flush=True)
        try:
            subprocess.run(['xcrun', 'simctl', 'shutdown', udid], check=False, timeout=90)
        except subprocess.TimeoutExpired:
            print('Simulator shutdown timed out', flush=True)
print('PASS: simulator screenshots' if '--snapshots' in sys.argv else
      'PASS: subscription collapse, cancellation and removal' if subscription_only else
      'PASS: connection, switching servers, IP details, Dynamic Type and landscape' if connection_only else
      'PASS: native iPhone UI, connection controls, import, profiles, themes, Dynamic Type, landscape')
