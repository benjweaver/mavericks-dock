#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
version=$(awk '/^Version:/{print $2}' control)
deb=packages/rootless/dev.benjweaver.mavericksdock_${version}_iphoneos-arm64.deb
test "$(dpkg-deb -f "$deb" Architecture)" = iphoneos-arm64
test "$(dpkg-deb -f "$deb" Package)" = dev.benjweaver.mavericksdock
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
dpkg-deb -x "$deb" "$dir"
lib="$dir/var/jb/Library"
bundle="$lib/PreferenceBundles/MavericksDockPrefs.bundle"
tweak="$lib/MobileSubstrate/DynamicLibraries/MavericksDock"
for file in "$bundle/MavericksDockPrefs" "$tweak.dylib"; do
    lipo -archs "$file" | grep -w arm64 | grep -w arm64e
    test "$(ldid -h "$file" | grep -c "^CDHash=")" -eq 2
    test "$(otool -arch all -l "$file" | grep -c "minos 15.0")" -eq 2
done
plutil -lint "$bundle/Root.plist" "$bundle/Info.plist" "$tweak.plist" "$lib/PreferenceLoader/Preferences/MavericksDock.plist"
test "$(plutil -extract CFBundleShortVersionString raw "$bundle/Info.plist")" = "$version"
test "$(plutil -extract Filter.Bundles.0 raw "$tweak.plist")" = com.apple.springboard
for scale in '' @2x @3x; do test -s "$bundle/icon$scale.png"; done
shasum -a 256 "$deb"
