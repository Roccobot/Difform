#!/usr/bin/env bash
# The Mac App Store package of Difform, from build/AppStore/Difform.app (make appstore), for
# Transporter: build/AppStorePkg/Difform-<version>.pkg. `make appstore-pkg` runs it.
#
#   STORE_IDENTITY            the 'Apple Distribution: ...' certificate, from the Keychain
#   STORE_INSTALLER_IDENTITY  the '3rd Party Mac Developer Installer: ...' certificate
#   STORE_PROFILE             the Mac App Store provisioning profile of com.roccobot.macos.difform,
#                             by default in difform-profiles/ of the clone, which git ignores
#
# The same steps that Aomidori's package learned the hard way: the profile without the browser's
# quarantine (ITMS-91109), the application and team identifiers that the profile grants added to
# the entitlements, the keys Xcode writes in every app it builds, and a package only from a tree
# with nothing uncommitted.
# Author: Rocco Casadei, a.k.a. Roccobot
set -euo pipefail

: "${STORE_IDENTITY:=Apple Distribution: Rocco Casadei (J6SM3AC6V9)}"
: "${STORE_INSTALLER_IDENTITY:=3rd Party Mac Developer Installer: Rocco Casadei (J6SM3AC6V9)}"
: "${STORE_PROFILE:=difform-profiles/com.roccobot.macos.difform.provisionprofile}"

SOURCE=build/AppStore/Difform.app
OUT=build/AppStorePkg
APP="$OUT/Difform.app"
PLIST="$APP/Contents/Info.plist"

if [[ -n "$(git status --porcelain)" ]]; then
  echo "The tree has changes not committed: commit them, then build the package again." >&2
  exit 1
fi
[[ -d "$SOURCE" ]] || { echo "No $SOURCE: run make appstore first." >&2; exit 1; }
[[ -f "$STORE_PROFILE" ]] || { echo "No provisioning profile at $STORE_PROFILE." >&2; exit 1; }

mkdir -p "$OUT"
rsync -a --delete "$SOURCE/" "$APP/"

# The keys Xcode writes in every app, which App Store Connect reads: the Xcode, the SDK and the Mac.
xcode="$(xcodebuild -version)"
sdk_version="$(xcrun --sdk macosx --show-sdk-version)"
sdk_build="$(xcrun --sdk macosx --show-sdk-build-version)"
for key in DTCompiler DTPlatformName DTPlatformVersion DTPlatformBuild DTSDKName DTSDKBuild DTXcode DTXcodeBuild BuildMachineOSBuild; do
  /usr/libexec/PlistBuddy -c "Delete :$key" "$PLIST" 2>/dev/null || true
done
/usr/libexec/PlistBuddy \
  -c "Add :DTCompiler string com.apple.compilers.llvm.clang.1_0" \
  -c "Add :DTPlatformName string macosx" \
  -c "Add :DTPlatformVersion string $sdk_version" \
  -c "Add :DTPlatformBuild string $sdk_build" \
  -c "Add :DTSDKName string macosx$sdk_version" \
  -c "Add :DTSDKBuild string $sdk_build" \
  -c "Add :DTXcode string $(sed -n 's/^Xcode \([0-9]*\)\.\([0-9]*\).*/\1\20/p' <<<"$xcode" | head -c 4)" \
  -c "Add :DTXcodeBuild string $(sed -n 's/^Build version //p' <<<"$xcode")" \
  -c "Add :BuildMachineOSBuild string $(sw_vers -buildVersion)" \
  "$PLIST"
plutil -lint "$PLIST" >/dev/null
if [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")" != "com.roccobot.macos.difform" ]]; then
  echo "The App Store edition's bundle identifier is not com.roccobot.macos.difform." >&2
  exit 1
fi

# The profile, without its extended attributes (cp -X alone is not enough: macOS puts the
# quarantine back on the copy), and the identifiers it grants.
work="$(mktemp -d)"
trap 'rm -r "$work"' EXIT
cp -X "$STORE_PROFILE" "$APP/Contents/embedded.provisionprofile"
xattr -c "$APP/Contents/embedded.provisionprofile"
security cms -D -i "$STORE_PROFILE" > "$work/profile.plist"
cp Resources/AppStore.entitlements "$work/store.entitlements"
/usr/libexec/PlistBuddy \
  -c "Add :com.apple.application-identifier string $(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.application-identifier' "$work/profile.plist")" \
  -c "Add :com.apple.developer.team-identifier string $(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.developer.team-identifier' "$work/profile.plist")" \
  "$work/store.entitlements"

codesign --force --sign "$STORE_IDENTITY" --timestamp=none --entitlements "$work/store.entitlements" "$APP"
codesign --verify --deep --strict "$APP"
if ! codesign -d --entitlements - --xml "$APP" 2>/dev/null | grep -q 'com.apple.security.app-sandbox'; then
  echo "The App Store edition is not sandboxed." >&2
  exit 1
fi
if otool -L "$APP/Contents/MacOS/Difform" | grep -q Sparkle || [[ -e "$APP/Contents/Frameworks" ]]; then
  echo "The App Store edition carries Sparkle." >&2
  exit 1
fi
quarantined="$(xattr -r "$APP" | grep 'com.apple.quarantine' || true)"
if [[ -n "$quarantined" ]]; then
  echo "A file in the App Store edition is in quarantine: the Mac App Store refuses it (ITMS-91109)." >&2
  echo "$quarantined" >&2
  exit 1
fi

version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
productbuild --component "$APP" /Applications --sign "$STORE_INSTALLER_IDENTITY" "$OUT/Difform-$version.pkg"
pkgutil --check-signature "$OUT/Difform-$version.pkg" >/dev/null
echo "Ready: $OUT/Difform-$version.pkg"
