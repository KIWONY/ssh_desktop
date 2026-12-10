#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="기원 SSH 데스크"
APP_DIR="$ROOT/dist/$APP_NAME.app"

cd "$ROOT"
swift build -c release

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp .build/release/SSHDesk "$APP_DIR/Contents/MacOS/SSHDesk"
cp scripts/ssh-askpass.sh "$APP_DIR/Contents/Resources/ssh-askpass.sh"
chmod 755 "$APP_DIR/Contents/Resources/ssh-askpass.sh"
cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>SSHDesk</string>
    <key>CFBundleIdentifier</key><string>local.sshdesk.app</string>
    <key>CFBundleName</key><string>기원 SSH 데스크</string>
    <key>CFBundleDisplayName</key><string>기원 SSH 데스크</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSAppleEventsUsageDescription</key><string>기원 SSH 데스크가 Terminal을 열어 SSH 세션을 시작합니다.</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
echo "Created: $APP_DIR"
