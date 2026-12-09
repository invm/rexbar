#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=build/RexBar.app
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
tag=$(git describe --tags --exact-match --match 'v*' 2>/dev/null || true)
if [ -n "$tag" ] && [ "$tag" != "v$version" ]; then
  echo "tag $tag does not match Info.plist version $version" >&2
  exit 1
fi
rm -rf build
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos13.0" -framework AppKit Sources/*.swift -o "build/RexBar-$arch"
done
lipo -create build/RexBar-arm64 build/RexBar-x86_64 -output "$app/Contents/MacOS/RexBar"
rm build/RexBar-arm64 build/RexBar-x86_64
cp Info.plist "$app/Contents/"
cp snapshot.lua "$app/Contents/Resources/"
codesign --force -s - "$app"
ditto -c -k --keepParent "$app" build/RexBar.zip
echo "built RexBar $version: $app and build/RexBar.zip"
