#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="build/QuickTranslate.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 -target arm64-apple-macos26.4 Sources/*.swift -o "$APP/Contents/MacOS/QuickTranslate"
swift Tools/make-icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
echo "Built $APP"

case "${1:-}" in
install)
    pkill -x QuickTranslate || true
    rm -rf /Applications/QuickTranslate.app
    cp -R "$APP" /Applications/
    open /Applications/QuickTranslate.app
    echo "Installed to /Applications/QuickTranslate.app"
    ;;
dist)
    mkdir -p "build/QuickTranslate"
    cp -R "$APP" "build/QuickTranslate/"
    cp INSTALL.txt "build/QuickTranslate/How to install.txt"
    ditto -c -k --keepParent "build/QuickTranslate" build/QuickTranslate.zip
    echo "Packed build/QuickTranslate.zip"
    ;;
esac
