#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="OpenNotch"
APP_VERSION="${1:-${VERSION:-0.1.0}}"
ARCH="$(uname -m)"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/${APP_NAME}.app"
DMG_NAME="${APP_NAME}-${APP_VERSION}-${ARCH}.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
SHA_PATH="${DMG_PATH}.sha256"
RW_DMG="$DIST_DIR/.${APP_NAME}-rw.dmg"
STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/opennotch-dmg.XXXXXX")"
MOUNT_DIR=""

cleanup() {
    if [[ -n "$MOUNT_DIR" && -d "$MOUNT_DIR" ]]; then
        hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
    fi
    rm -rf "$STAGE_DIR" "$RW_DMG"
}
trap cleanup EXIT

echo "[OpenNotch] Construyendo bundle release v${APP_VERSION}..."
VERSION="$APP_VERSION" "$ROOT_DIR/scripts/bundle.sh" --release

if [[ ! -d "$APP_DIR" ]]; then
    echo "Error: no se encontró $APP_DIR" >&2
    exit 1
fi

echo "[OpenNotch] Preparando staging de volumen DMG..."
cp -R "$APP_DIR" "$STAGE_DIR/${APP_NAME}.app"
ln -s /Applications "$STAGE_DIR/Applications"

if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$STAGE_DIR/.VolumeIcon.icns"
fi

rm -f "$RW_DMG" "$DMG_PATH" "$SHA_PATH"

if [[ -n "${CI:-}" ]]; then
    # Headless CI path: single atomic compressed DMG creation (avoids mount/Spotlight race conditions)
    echo "[OpenNotch] Empaquetando DMG comprimido directo (modo CI)..."
    hdiutil create \
        -volname "$APP_NAME" \
        -srcfolder "$STAGE_DIR" \
        -fs HFS+ \
        -format UDZO \
        -imagekey zlib-level=9 \
        -ov \
        "$DMG_PATH" >/dev/null
else
    # Interactive macOS path: custom volume icon + classic drag-to-Applications Finder layout
    echo "[OpenNotch] Creando imagen temporal de lectura/escritura..."
    hdiutil create \
        -volname "$APP_NAME" \
        -srcfolder "$STAGE_DIR" \
        -fs HFS+ \
        -format UDRW \
        -ov \
        "$RW_DMG" >/dev/null

    ATTACH_OUT="$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG")"
    MOUNT_DIR="$(echo "$ATTACH_OUT" | awk -F'\t' '/\/Volumes\// {print $NF; exit}')"

    if [[ -n "$MOUNT_DIR" && -d "$MOUNT_DIR" ]]; then
        if command -v SetFile >/dev/null 2>&1 && [[ -f "$MOUNT_DIR/.VolumeIcon.icns" ]]; then
            SetFile -a C "$MOUNT_DIR" || true
        fi

        if pgrep -x Finder >/dev/null 2>&1; then
            osascript <<EOF >/dev/null 2>&1 || true
tell application "Finder"
    tell disk "${APP_NAME}"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {240, 180, 780, 500}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 96
        set position of item "${APP_NAME}.app" of container window to {150, 155}
        set position of item "Applications" of container window to {390, 155}
        close
        open
        update without registering applications
        delay 0.5
        close
    end tell
end tell
EOF
        fi

        sync
        for attempt in 1 2 3; do
            if hdiutil detach "$MOUNT_DIR" >/dev/null 2>&1; then
                MOUNT_DIR=""
                break
            fi
            sleep 1
        done
        if [[ -n "$MOUNT_DIR" ]]; then
            hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
            MOUNT_DIR=""
        fi
    fi

    echo "[OpenNotch] Comprimiendo DMG final ($DMG_NAME)..."
    hdiutil convert "$RW_DMG" \
        -format UDZO \
        -imagekey zlib-level=9 \
        -ov \
        -o "$DMG_PATH" >/dev/null
fi

echo "[OpenNotch] Verificando integridad del DMG..."
hdiutil verify "$DMG_PATH" >/dev/null

(cd "$DIST_DIR" && shasum -a 256 "$DMG_NAME" > "$SHA_PATH")

DMG_SIZE="$(du -sh "$DMG_PATH" | awk '{print $1}')"
SHA_VALUE="$(awk '{print $1}' "$SHA_PATH")"

echo "[OpenNotch] Release listo:"
echo "  DMG:    $DMG_PATH ($DMG_SIZE)"
echo "  SHA256: $SHA_VALUE"
