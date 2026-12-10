#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if pgrep -x "NotchApp" >/dev/null 2>&1; then
    echo "[Notch] Cerrando instancia previa..."
    pkill -x "NotchApp" || true
    sleep 0.3
fi

"$ROOT_DIR/scripts/bundle.sh" "${1:---release}"

echo "[Notch] Abriendo dist/Notch.app..."
open "$ROOT_DIR/dist/Notch.app"
