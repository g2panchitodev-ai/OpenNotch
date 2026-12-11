#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

CONFIG="release"
if [[ "${1:-}" == "--debug" ]]; then
    CONFIG="debug"
elif [[ "${1:-}" == "--release" || -z "${1:-}" ]]; then
    CONFIG="release"
else
    echo "Uso: $0 [--release | --debug]" >&2
    exit 1
fi

APP_NAME="OpenNotch"
APP_VERSION="${VERSION:-0.1.0}"
EXECUTABLE_NAME="NotchApp"
BUNDLE_ID="${NOTCH_BUNDLE_ID:-dev.fcojrdzs.notch}"
SIGN_IDENTITY="${NOTCH_SIGN_IDENTITY:--}"
APP_DIR="$ROOT_DIR/dist/${APP_NAME}.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "[OpenNotch] Compilando Swift 6 ($CONFIG, v$APP_VERSION) sin Xcode..."
if [[ "$CONFIG" == "release" ]]; then
    swift build -c release --product "$EXECUTABLE_NAME"
else
    swift build -c debug --product "$EXECUTABLE_NAME"
fi

BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"
BIN_PATH="$BIN_DIR/$EXECUTABLE_NAME"

if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: binario no encontrado en $BIN_PATH" >&2
    exit 1
fi

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$EXECUTABLE_NAME"
chmod +x "$MACOS_DIR/$EXECUTABLE_NAME"

if [[ "$CONFIG" == "release" ]]; then
    strip -x "$MACOS_DIR/$EXECUTABLE_NAME" 2>/dev/null || true
fi

ICON_SOURCE="$ROOT_DIR/Resources/AppIcon-source.jpg"
ICON_ICNS="$ROOT_DIR/Resources/AppIcon.icns"
ICON_PREVIEW="$ROOT_DIR/Resources/AppIcon-1024.png"

if [[ -f "$ICON_SOURCE" ]]; then
    if [[ ! -f "$ICON_ICNS" || "$ICON_SOURCE" -nt "$ICON_ICNS" ]]; then
        echo "[Notch] Generando AppIcon.icns (especificación squircle macOS)..."
        "$ROOT_DIR/scripts/generate-icon.swift" "$ICON_SOURCE" "$ICON_ICNS" "$ICON_PREVIEW"
    fi
    cp "$ICON_ICNS" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>es</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${EXECUTABLE_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>OpenNotch necesita permiso de Automatización para leer la canción actual y controlar la reproducción en Spotify.</string>
    <key>NSSupportsAutomaticTermination</key>
    <false/>
    <key>NSSupportsSuddenTermination</key>
    <false/>
</dict>
</plist>
EOF

echo "[Notch] Firmando bundle ($SIGN_IDENTITY)..."
codesign --force --deep --sign "$SIGN_IDENTITY" --identifier "$BUNDLE_ID" "$APP_DIR"
touch "$APP_DIR"

SIZE_HUMAN="$(du -sh "$APP_DIR" | awk '{print $1}')"
echo "[Notch] Bundle listo: $APP_DIR ($SIZE_HUMAN, modo $CONFIG)"
