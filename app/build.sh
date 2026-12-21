#!/bin/bash
# Builds a Universal 2 (Intel x86_64 + Apple silicon arm64) Trackrim.app, ad-hoc signed.
set -euo pipefail

source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
destination="${1:-"$source_dir/../build/Trackrim.app"}"
mkdir -p "$(dirname "$destination")"
destination="$(cd "$(dirname "$destination")" && pwd)/$(basename "$destination")"
[[ "$destination" == *.app ]] || { echo "Choose a destination ending in .app." >&2; exit 1; }

staging="$(mktemp -d "$(dirname "$destination")/.trackrim-build.XXXXXX")"
trap 'rm -rf "$staging"' EXIT
sdk="$(xcrun --sdk macosx --show-sdk-path)"
app="$staging/Trackrim.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$staging/AppIcon.iconset"

xcrun swift "$source_dir/DrawIcon.swift" "$staging/AppIcon.iconset"
iconutil --convert icns "$staging/AppIcon.iconset" --output "$app/Contents/Resources/AppIcon.icns"

sources=(
    "$source_dir/GestureEngine.swift"
    "$source_dir/Control.swift"
    "$source_dir/Theme.swift"
    "$source_dir/Multitouch.swift"
    "$source_dir/SystemControls.swift"
    "$source_dir/Preferences.swift"
    "$source_dir/HUD.swift"
    "$source_dir/Actions.swift"
    "$source_dir/InputGuard.swift"
    "$source_dir/SettingsView.swift"
    "$source_dir/main.swift"
)
for arch in arm64 x86_64; do
    xcrun swiftc -sdk "$sdk" -target "$arch-apple-macosx13.0" -O -module-name Trackrim \
        "${sources[@]}" -o "$staging/Trackrim-$arch"
done
lipo -create "$staging/Trackrim-arm64" "$staging/Trackrim-x86_64" -output "$app/Contents/MacOS/Trackrim"
cp "$source_dir/Info.plist" "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist" >/dev/null
codesign --force --options runtime --sign - "$app"
codesign --verify --strict "$app"

rm -rf "$destination"
mv "$app" "$destination"
echo "$destination"
