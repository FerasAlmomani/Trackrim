#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -O "$root/app/GestureEngine.swift" "$root/app/Control.swift" "$root/tests/main.swift" -o "$tmp/tests"
"$tmp/tests"
