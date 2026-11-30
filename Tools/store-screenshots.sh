#!/usr/bin/env bash
# The screenshots of the Mac App Store page and of the site: six scenes over the two sample files,
# in English (Assets/Screenshots) and in Italian (Assets/Screenshots/it), 2560 by 1600 pixels on a
# Retina screen. Each comes from the app's own screenshot mode (--screenshot), which draws one
# window without taking the focus, saves it and quits; the settings of each scene are given on the
# command line, in the argument domain, so the owner's preferences are not changed.
# The windows do appear on the screen for a moment: run it only with the owner's yes (Rules.md,
# the tests on the app). Afterwards the sample pair is removed from the recent comparisons.
# Author: Rocco Casadei, a.k.a. Roccobot
set -euo pipefail

APP=build/Difform.app/Contents/MacOS/Difform
A="$PWD/Resources/Samples/Sample file 1.txt"
B="$PWD/Resources/Samples/Sample file 2.txt"
[[ -x "$APP" ]] || { echo "No $APP: run make first." >&2; exit 1; }

shot() {
  local folder="$1" language="$2" name="$3"
  shift 3
  mkdir -p "$folder"
  "$APP" "$A" "$B" --screenshot "$PWD/$folder/$name.png" -language "$language" "$@"
  echo "$folder/$name.png $(sips -g pixelWidth -g pixelHeight "$folder/$name.png" | awk '/pixel/{printf "%s ", $2}')"
}

for pair in "Assets/Screenshots en" "Assets/Screenshots/it it"; do
  read -r folder language <<<"$pair"
  shot "$folder" "$language" 01-side-by-side-light -appearance light -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 02-side-by-side-dark -appearance dark -viewMode blocks -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 03-line-by-line-light -appearance light -viewMode blocks -lineByLine YES -diffPalette clear
  shot "$folder" "$language" 04-unified-dark -appearance dark -viewMode unified -lineByLine NO -diffPalette clear
  shot "$folder" "$language" 05-classic-palette-light -appearance light -viewMode blocks -lineByLine NO -diffPalette classic
  shot "$folder" "$language" 06-breeze-palette-dark -appearance dark -viewMode blocks -lineByLine NO -diffPalette sea
done
