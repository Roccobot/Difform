#!/usr/bin/env bash
# The screenshots of the Mac App Store page and of the site: ten scenes, in English
# (Assets/Screenshots/en) and in Italian (Assets/Screenshots/it), 2560 by 1600 pixels on a Retina
# screen, the most the Mac App Store shows for one language.
#
# Nine come from the app's own screenshot mode (--screenshot), which draws one window without
# taking the focus, saves it and quits; the settings of each scene are given on the command line,
# in the argument domain, so the owner's preferences are not changed. The fifth is a Finder window
# with Difform's documents, made by a test instance through its agent server, and photographed
# with screencapture (it needs the screen recording permission; without it the scene is skipped).
# The windows do appear on the screen: run it only with the owner's yes (Rules.md, the tests on
# the app). The owner's copy must be closed, since the test instance takes the agent endpoint.
# Afterwards the recent comparisons and the comparison window's frame are put back.
#
# With `site` it takes only the four pictures of the site and its link preview, in English, and
# writes them in the hub's clone next to this one (Difform/images).
# Author: Rocco Casadei, a.k.a. Roccobot
set -euo pipefail

APP=build/Difform.app/Contents/MacOS/Difform
SAMPLES="$PWD/Resources/Samples"
TEST="$HOME/Developer/_TestFiles/Difform"
FOLDERS="$TEST/Cartelle"
DOCS="$TEST/Documents"
[[ -x "$APP" ]] || { echo "No $APP: run make first." >&2; exit 1; }
[[ -d "$FOLDERS/website-v1" ]] || { echo "No sample folders in $FOLDERS." >&2; exit 1; }

prefs="$(mktemp)"
defaults export com.roccobot.difform "$prefs"
restore() {
  python3 - "$prefs" <<'PY'
import plistlib, subprocess, sys
before = plistlib.load(open(sys.argv[1], 'rb'))
now = plistlib.loads(subprocess.run(['defaults', 'export', 'com.roccobot.difform', '-'], capture_output=True, check=True).stdout)
for key in ['recentPairs2', 'NSWindow Frame DifformComparisonWindow']:
    if key in before: now[key] = before[key]
    else: now.pop(key, None)
subprocess.run(['defaults', 'import', 'com.roccobot.difform', '-'], input=plistlib.dumps(now), check=True)
PY
  rm "$prefs"
}
trap restore EXIT

size() { sips -g pixelWidth -g pixelHeight "$1" | awk '/pixel/{printf "%s ", $2}'; }

# shot <folder> <language> <name> [ENV=value ...] -- [-key value ...]: the two sample files, or the
# two sample folders with FOLDERS=1.
shot() {
  local folder="$1" language="$2" name="$3"; shift 3
  local env=() a="$SAMPLES/Sample file 1.txt" b="$SAMPLES/Sample file 2.txt"
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    if [[ "$1" == "FOLDERS=1" ]]; then a="$FOLDERS/website-v1"; b="$FOLDERS/website-v2"; else env+=("$1"); fi
    shift
  done
  [[ $# -gt 0 ]] && shift
  mkdir -p "$folder"
  [[ "$folder" == /* ]] || folder="$PWD/$folder"
  # The size of the text is the one the app starts with, not the owner's.
  env ${env[@]+"${env[@]}"} "$APP" "$a" "$b" --screenshot "$folder/$name.png" -language "$language" -fontSize "${FONT:-14}" "$@"
  echo "$folder/$name.png $(size "$folder/$name.png")"
}

# The settings' Colors tab, photographed with screencapture while the app holds the window open
# (DIFFORM_DEMO_HOLD): the app's own drawing leaves the chosen tab of the glass tab bar blank.
settings_shot() {
  local folder="$1" language="$2" name="$3" title id
  title="Settings"; [[ "$language" == "it" ]] && title="Impostazioni"
  mkdir -p "$folder"
  env DIFFORM_DEMO_SETTINGS=1 DIFFORM_SETTINGS_TAB=theme DIFFORM_DEMO_HOLD=1 "$APP" "$SAMPLES/Sample file 1.txt" "$SAMPLES/Sample file 2.txt" \
    --screenshot /dev/null -language "$language" -appearance light -diffPalette clear &
  local pid=$!
  sleep 5
  id="$(swift Tools/window-id.swift Difform "$title")"
  if [[ -n "$id" ]]; then screencapture -x -o -l"$id" "$folder/$name.png"; fi
  kill "$pid"
  wait "$pid" 2>/dev/null || true
  echo "$folder/$name.png $(size "$folder/$name.png")"
}

finder_shot() {
  local folder="$1" name="$2"
  python3 - "$DOCS" <<'PY'
import json, os, subprocess, sys, time, urllib.request
docs = sys.argv[1]
os.makedirs(docs, exist_ok=True)
endpoint = os.path.expanduser('~/Library/Application Support/Difform/agent-endpoint.json')
if os.path.exists(endpoint): os.remove(endpoint)
subprocess.run(['open', '-n', '-g', 'build/Difform.app', '--env', 'DIFFORM_DEBUG_KEYS=1'], check=True)
for _ in range(30):
    if os.path.exists(endpoint): break
    time.sleep(0.5)
ep = json.load(open(endpoint))
def call(method, body):
    req = urllib.request.Request(f"http://127.0.0.1:{ep['port']}/v1/{method}", data=json.dumps(body).encode(), method='POST',
                                 headers={'Content-Type': 'application/json', 'Authorization': 'Bearer ' + ep['token']})
    return json.loads(urllib.request.urlopen(req, timeout=20).read())['result']
samples = os.path.join(os.getcwd(), 'Resources/Samples')
test = os.path.dirname(docs)
pairs = [('Proverbs', f'{samples}/Sample file 1.txt', f'{samples}/Sample file 2.txt'),
         ('Lighthouse letter', f'{test}/Assenza/Lettera.txt', f'{test}/Assenza/Lettera-bozza.txt'),
         ('Website styles', f'{test}/Cartelle/website-v1/css/style.css', f'{test}/Cartelle/website-v2/css/style.css'),
         ('Website home page', f'{test}/Cartelle/website-v1/index.html', f'{test}/Cartelle/website-v2/index.html')]
for title, left, right in pairs:
    cid = call('open_comparison', {'left_path': left, 'right_path': right})['comparison_id']
    for fmt in ('package', 'reference'):
        target = os.path.join(docs, title)
        if not os.path.exists(target + ('.difform' if fmt == 'package' else '.dre')):
            call('save_comparison', {'comparison_id': cid, 'path': target, 'format': fmt})
    call('close_comparison', {'comparison_id': cid, 'discard_edits': True})
os.kill(ep['pid'], 15)
time.sleep(1)
if os.path.exists(endpoint): os.remove(endpoint)
PY
  osascript <<OSA
tell application "Finder"
  set w to make new Finder window to (POSIX file "$DOCS" as alias)
  set current view of w to icon view
  set icon size of icon view options of w to 256
  set shows icon preview of icon view options of w to false
  set statusbar visible of w to false
  set pathbar visible of w to false
  set arrangement of icon view options of w to arranged by name
  set toolbar visible of w to true
  set sidebar width of w to 0
  set bounds of w to {120, 120, 1400, 920}
end tell
OSA
  sleep 2
  local id
  id="$(swift Tools/window-id.swift Finder "$(basename "$DOCS")")"
  mkdir -p "$folder"
  if [[ -n "$id" ]] && screencapture -x -o -l"$id" "$folder/$name.png" && [[ -s "$folder/$name.png" ]]; then
    echo "$folder/$name.png $(size "$folder/$name.png")"
  else
    echo "Finder scene skipped: no screen recording permission, or no window." >&2
  fi
  osascript -e "tell application \"Finder\" to if exists window \"$(basename "$DOCS")\" then close window \"$(basename "$DOCS")\""
}

if [[ "${1:-}" == "site" ]]; then
  IMAGES="$PWD/../roccobot.github.io/Difform/images"
  [[ -d "$IMAGES" ]] || { echo "No $IMAGES." >&2; exit 1; }
  shots="$(mktemp -d)"
  # A little larger than the app's own size: the page shows the pictures at half their width.
  FONT=17
  shot "$shots" en 01-side-by-side-light -- -appearance light -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$shots" en 02-side-by-side-dark -- -appearance dark -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$shots" en 03-line-by-line-light -- -appearance light -viewMode blocks -lineByLine YES -diffPalette clear
  shot "$shots" en 04-unified-dark -- -appearance dark -viewMode unified -lineByLine NO -diffPalette clear
  for name in 01-side-by-side-light 02-side-by-side-dark 03-line-by-line-light 04-unified-dark; do
    sips -Z 1600 "$shots/$name.png" --out "$shots/$name-1600.png" >/dev/null
    sips -s format jpeg -s formatOptions 88 "$shots/$name-1600.png" --out "$IMAGES/$name.jpg" >/dev/null
  done
  rm -r "$shots"
  Tools/link-preview.sh "$IMAGES/preview.jpg"
  exit 0
fi

for pair in "Assets/Screenshots/en en" "Assets/Screenshots/it it"; do
  read -r folder language <<<"$pair"
  # Only the ten scenes: 00-hero.png is made by hand and stays.
  rm -f "$folder"/0[1-9]*.png "$folder"/10*.png
  shot "$folder" "$language" 01-side-by-side-light -- -appearance light -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 02-semi-manual-editing DIFFORM_DEMO_EDIT=1 -- -appearance light -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 03-free-editing DIFFORM_DEMO_FREE=1 -- -appearance light -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 04-save-comparison DIFFORM_DEMO_SAVE=1 -- -appearance light -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 06-folders FOLDERS=1 -- -appearance light -diffPalette clear
  shot "$folder" "$language" 07-unified-dark -- -appearance dark -viewMode unified -lineByLine NO -diffPalette clear
  settings_shot "$folder" "$language" 08-colors-settings
  shot "$folder" "$language" 09-tour DIFFORM_DEMO_TOUR=3 -- -appearance light -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 10-breeze-dark -- -appearance dark -viewMode blocks -lineByLine NO -diffPalette sea
done
finder_shot Assets/Screenshots/en 05-finder-documents
cp Assets/Screenshots/en/05-finder-documents.png Assets/Screenshots/it/05-finder-documents.png 2>/dev/null || true
