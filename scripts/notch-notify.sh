#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
    echo "Uso: $0 <título> [cuerpo] [app]" >&2
    echo "Ejemplo: $0 \"Build listo\" \"Notch MVP compilado en 2.1s\" \"Terminal\"" >&2
    exit 1
fi

export NOTCH_TITLE="$1"
export NOTCH_BODY="${2:-}"
export NOTCH_APP="${3:-Terminal}"

swift -e '
import Foundation
let env = ProcessInfo.processInfo.environment
DistributedNotificationCenter.default().postNotificationName(
    Notification.Name("dev.fcojrdzs.notch.notify"),
    object: nil,
    userInfo: [
        "title": env["NOTCH_TITLE"] ?? "",
        "body": env["NOTCH_BODY"] ?? "",
        "app": env["NOTCH_APP"] ?? "Terminal"
    ],
    deliverImmediately: true
)
'
