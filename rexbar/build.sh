#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=build/RexBar.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.0" -framework AppKit Sources/*.swift -o "$app/Contents/MacOS/RexBar"
cp Info.plist "$app/Contents/"
cp snapshot.lua "$app/Contents/Resources/"
codesign --force -s - "$app"
echo "built $app"
