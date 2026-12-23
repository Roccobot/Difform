#!/usr/bin/env bash
# The link preview of the site, from Assets/Preview/preview.html: 1200 by 630, rendered at twice the
# size by Playwright's Chromium (the environment of scripts/feedback-check.py) and scaled down, as a
# JPEG under 300 KB. After it, raise the v= number of the image in the page's meta tags.
#   Tools/link-preview.sh ../roccobot.github.io/Difform/images/preview.jpg
# Author: Rocco Casadei, a.k.a. Roccobot
set -euo pipefail
work="$(mktemp -d)"
trap 'rm -r "$work"' EXIT
"${PLAYWRIGHT_PYTHON:-$HOME/.venvs/df-playwright/bin/python}" - "file://$PWD/Assets/Preview/preview.html" "$work/preview@2x.png" <<'PY'
import sys
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page(viewport={'width': 1200, 'height': 630}, device_scale_factor=2)
    page.goto(sys.argv[1], wait_until='networkidle')
    page.screenshot(path=sys.argv[2])
    browser.close()
PY
sips -Z 1200 "$work/preview@2x.png" --out "$work/preview.png" >/dev/null
sips -s format jpeg -s formatOptions 88 "$work/preview.png" --out "$1" >/dev/null
echo "$1 $(stat -f %z "$1") bytes"
