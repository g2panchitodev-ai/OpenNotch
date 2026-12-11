#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if pgrep -x "NotchApp" >/dev/null 2>&1; then
    echo "[OpenNotch] Cerrando instancia previa..."
    pkill -x "NotchApp" || true
    sleep 0.3
fi

"$ROOT_DIR/scripts/bundle.sh" "${1:---release}"

echo "[OpenNotch] Abriendo dist/OpenNotch.app..."
open "$ROOT_DIR/dist/OpenNotch.app"
