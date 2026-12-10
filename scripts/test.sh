#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

CLT_FW="/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
CLT_PLUGINS="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"

if [[ -d "$CLT_FW/Testing.framework" ]]; then
    swift test --enable-swift-testing --disable-xctest \
      -Xswiftc -F"$CLT_FW" \
      -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays \
      -Xswiftc -plugin-path -Xswiftc "$CLT_PLUGINS" \
      -Xlinker -F"$CLT_FW" -Xlinker -rpath -Xlinker "$CLT_FW"
else
    swift test
fi
