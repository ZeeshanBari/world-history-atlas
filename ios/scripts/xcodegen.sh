#!/bin/bash
# Gets XcodeGen from its own releases. On the GitHub Macs, `brew install` took up to 25 minutes.
set -e
curl -fsSL --retry 3 -o "$RUNNER_TEMP/xcodegen.zip" "https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip"
unzip -qo "$RUNNER_TEMP/xcodegen.zip" -d "$RUNNER_TEMP/xcodegen-tool"
bin=$(find "$RUNNER_TEMP/xcodegen-tool" -type d -name bin | head -1)
echo "$bin" >> "$GITHUB_PATH"
chmod +x "$bin/xcodegen"; "$bin/xcodegen" --version
