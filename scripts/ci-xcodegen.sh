set -euo pipefail
version=2.49.1
digest=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b
directory=$(mktemp -d "$RUNNER_TEMP/svoi-xcodegen.XXXXXX")
cd "$directory"
curl --fail --location --silent --show-error --retry 3 "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip" -o xcodegen.zip
echo "$digest  xcodegen.zip" | shasum -a 256 -c -
unzip -q xcodegen.zip
xcodegen/bin/xcodegen --version
echo "$directory/xcodegen/bin" >> "$GITHUB_PATH"
