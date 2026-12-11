#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
CLT_FW="/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
CLT_PLUGINS="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"

# Only inject CLT Testing.framework flags when running strictly on Command Line Tools without Xcode.
# When full Xcode is active (e.g. GitHub Actions macos-15 runners), SwiftPM resolves Testing natively.
if [[ "$DEV_DIR" == "/Library/Developer/CommandLineTools" && -d "$CLT_FW/Testing.framework" ]]; then
    swift test --enable-swift-testing --disable-xctest \
      -Xswiftc -F"$CLT_FW" \
      -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays \
      -Xswiftc -plugin-path -Xswiftc "$CLT_PLUGINS" \
      -Xlinker -F"$CLT_FW" -Xlinker -rpath -Xlinker "$CLT_FW"
else
    swift test --enable-swift-testing
fi
