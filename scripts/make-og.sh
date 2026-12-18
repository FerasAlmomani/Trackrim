#!/bin/sh
# Renders scripts/og-image.html to web/static/assets/og-image.png (1200x630) with headless Chrome.
# usage: sh scripts/make-og.sh
set -e
cd "$(dirname "$0")/.."
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
"$CHROME" --headless=new --hide-scrollbars --force-device-scale-factor=1 --window-size=1200,630 \
  --allow-file-access-from-files --screenshot="$PWD/web/static/assets/og-image.png" "file://$PWD/scripts/og-image.html"
