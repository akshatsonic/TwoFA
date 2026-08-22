#!/bin/bash
# Builds the 2FA menu bar app into a real, double-clickable 2FA.app bundle.
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="2FA"
EXECUTABLE_NAME="TwoFA"
APP_DIR="${APP_NAME}.app"

echo "==> Building release binary…"
swift build -c release

echo "==> Assembling ${APP_DIR}…"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS"
mkdir -p "${APP_DIR}/Contents/Resources"

cp ".build/release/${EXECUTABLE_NAME}" "${APP_DIR}/Contents/MacOS/${EXECUTABLE_NAME}"
cp "Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"

if [ -d "Resources/AppIcon.iconset" ]; then
    echo "==> Building app icon…"
    iconutil -c icns "Resources/AppIcon.iconset" -o "${APP_DIR}/Contents/Resources/AppIcon.icns"
fi

echo "==> Code signing (ad-hoc)…"
codesign --force --deep --sign - "${APP_DIR}"

echo ""
echo "Done! ${APP_DIR} is ready."
echo "Move it to /Applications, then double-click it to launch."
echo "Look for '2FA' in your menu bar."
