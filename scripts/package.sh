#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
app="${1:-$root/build/Trackrim.app}"
codesign --verify --deep --strict "$app"
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
mkdir -p "$root/dist"
name="Trackrim-$version.zip"
ditto -c -k --norsrc --keepParent "$app" "$root/dist/$name"
(cd "$root/dist" && shasum -a 256 "$name" > "$name.sha256" && unzip -tq "$name")
echo "$root/dist/$name"
