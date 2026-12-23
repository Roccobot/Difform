# Builds Difform.app (release, Apple Silicon) with the command line tool and the agent connector.
#   make          build build/Difform.app
#   make appstore build the Mac App Store edition (build/AppStore/Difform.app)
#   make appstore-pkg  sign it for the Store and make the package for Transporter (build/AppStorePkg)
#   make release  sign, notarize and zip the full version (build/Release)
#   make test     run the engine's tests
#   make install  copy the app to /Applications
#   make icon-files  write the app icon as PNG in Assets/Icon, and the About intro layers in Assets/Icon/intro (from Assets/Icon/Difform.icon)
#   make glyph    draw the icon's glyph again (Tools/MakeGlyph.swift)
#   make doc-icons  draw the .dre and .difform document icons again (Tools/MakeDocIcons.swift)
#   make icon-svg  write the vector copies of the icon's six looks again (Tools/MakeIconSVG.swift)
#   make clean

APP      := build/Difform.app
# Sparkle.framework from the binary package (Package.swift); its tools are in the bin folder.
SPARKLE     = $(shell find .build/artifacts -type d -path '*/Sparkle.xcframework/macos-*/Sparkle.framework' -prune | head -n 1)
SPARKLE_BIN := .build/artifacts/sparkle/Sparkle/bin
# Where sign_update takes the update key: the Keychain (account difform), or, with
# SPARKLE_KEY="--ed-key-file -", standard input (the key from the backup zip, piped in, so macOS
# shows no Keychain prompt and no copy of the key lands in a file).
SPARKLE_KEY ?= --account difform
# Signs Sparkle's nested code inside out, then the framework: $(1) is the codesign command with its
# identity, $(2) the app's Contents folder. No --deep: it would sign the Downloader without its
# entitlements.
define sign_sparkle
	$(1) --preserve-metadata=entitlements "$(2)/Frameworks/Sparkle.framework/Versions/B/XPCServices/Downloader.xpc"
	$(1) "$(2)/Frameworks/Sparkle.framework/Versions/B/XPCServices/Installer.xpc"
	$(1) "$(2)/Frameworks/Sparkle.framework/Versions/B/Autoupdate"
	$(1) "$(2)/Frameworks/Sparkle.framework/Versions/B/Updater.app"
	$(1) "$(2)/Frameworks/Sparkle.framework"
endef
CONTENTS := $(APP)/Contents
CONFIG   ?= release
BIN      = $(shell swift build -c $(CONFIG) --arch arm64 --show-bin-path)

.PHONY: all app shared appstore appstore-pkg release test install clean icon icon-files glyph doc-icons icon-svg

all: app

# What the two editions share, assembled once in build/Shared/Contents: Info.plist, texts,
# samples, privacy manifest, icons. Each edition copies it, then adds its own executable and parts.
SHARED := build/Shared/Contents
shared: icon
	rm -rf build/Shared
	mkdir -p "$(SHARED)/Resources"
	cp Resources/Info.plist "$(SHARED)/Info.plist"
	cp -R Resources/en.lproj Resources/it.lproj Resources/Samples Resources/PrivacyInfo.xcprivacy "$(SHARED)/Resources/"
	cp build/AppIcon.icns "$(SHARED)/Resources/AppIcon.icns"
	# The icon of the information panel: the standard light look, as Icon Composer draws it.
	cp build/icon-1024.png "$(SHARED)/Resources/AboutIcon.png"
	# Its introduction: the base, the glyph's shapes and each stroke's shadow, apart
	# (Tools/MakeIntroLayers.swift).
	cp build/intro/intro-*.png "$(SHARED)/Resources/"
	# The two document icons (.dre and .difform), from the PNGs that make doc-icons draws.
	for d in dre difform; do \
		mkdir -p build/$$d.iconset && \
		for s in 16 32 128 256 512; do \
			sips -z $$s $$s Assets/Icon/Documents/$$d.png --out build/$$d.iconset/icon_$${s}x$${s}.png >/dev/null; \
			x=$$((s*2)); sips -z $$x $$x Assets/Icon/Documents/$$d.png --out build/$$d.iconset/icon_$${s}x$${s}@2x.png >/dev/null; \
		done && iconutil -c icns build/$$d.iconset -o "$(SHARED)/Resources/$$d-document.icns"; \
	done
	# The layered icon (light, dark, clear and tinted, chosen by macOS) and the accent color
	# that native controls take (AccentColor), compiled by Xcode's actool into Assets.car; the
	# flat AppIcon.icns stays as the fallback.
	if xcrun --find actool >/dev/null 2>&1; then \
		mkdir -p build/icon-car && \
		xcrun actool "$(CURDIR)/Assets/Icon/Difform.icon" "$(CURDIR)/Assets/Colors.xcassets" --compile "$(CURDIR)/build/icon-car" \
			--platform macosx --target-device mac --minimum-deployment-target 26.0 --app-icon Difform --accent-color AccentColor \
			--output-partial-info-plist "$(CURDIR)/build/icon-car/partial.plist" \
			--errors --warnings --output-format human-readable-text >/dev/null && \
		cp build/icon-car/Assets.car "$(SHARED)/Resources/Assets.car"; \
	else echo "actool not found: shipping the flat icon only"; fi
	printf 'APPL????' > "$(SHARED)/PkgInfo"

# The full version: the shared parts, the app with Sparkle, the command line tool, the agent
# connector and the agent's menu bar icon.
app: shared
	swift build -c $(CONFIG) --arch arm64
	rm -rf "$(APP)"
	mkdir -p "$(CONTENTS)"
	ditto "$(SHARED)" "$(CONTENTS)"
	mkdir -p "$(CONTENTS)/MacOS" "$(CONTENTS)/Helpers"
	cp "$(BIN)/Difform" "$(CONTENTS)/MacOS/Difform"
	cp "$(BIN)/difform-cli" "$(CONTENTS)/Helpers/difform"
	cp "$(BIN)/difform-mcp" "$(CONTENTS)/Helpers/difform-mcp"
	cp Resources/MenuBarIcon.pdf "$(CONTENTS)/Resources/"
	# Sparkle (automatic updates of the full version), from the official binary package SwiftPM
	# fetched, where the executable's rpath looks. ditto keeps the framework's symlinks; the binaries
	# stay universal, as Sparkle ships them (ditto --arch doesn't thin signed code).
	mkdir -p "$(CONTENTS)/Frameworks"
	ditto "$(SPARKLE)" "$(CONTENTS)/Frameworks/Sparkle.framework"
	otool -L "$(CONTENTS)/MacOS/Difform" | grep -q '@rpath/Sparkle.framework/' || { echo "The app does not link Sparkle through @rpath." >&2; exit 1; }
	$(call sign_sparkle,codesign --force --sign -,$(CONTENTS))
	codesign --force --sign - "$(CONTENTS)/Helpers/difform"
	codesign --force --sign - "$(CONTENTS)/Helpers/difform-mcp"
	codesign --force --sign - "$(APP)"
	-/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$(APP)"
	@echo "Built $(APP)"

icon: build/AppIcon.icns build/intro/intro-base.png

# Icon Composer's own renderer (Xcode), which draws the layered icon as macOS shows it.
ICTOOL := $(shell xcode-select -p 2>/dev/null)/../Applications/Icon Composer.app/Contents/Executables/ictool

# The flat icon (the fallback) is the layered icon's default look, drawn by Icon Composer; without
# Xcode, Assets/Icon/Difform-1024.png (the same look, kept in the project) is used.
build/AppIcon.icns: Assets/Icon/Difform.icon/icon.json Assets/Icon/Difform.icon/Assets/glyph.png
	mkdir -p build/AppIcon.iconset
	if [ -x "$(ICTOOL)" ]; then \
		"$(ICTOOL)" Assets/Icon/Difform.icon --export-image --output-file build/icon-1024.png \
			--platform macOS --rendition Default --width 1024 --height 1024 --scale 1 >/dev/null; \
	else cp Assets/Icon/Difform-1024.png build/icon-1024.png; fi
	# Icon Composer draws the shape edge to edge; macOS icons keep it in the central 824 points.
	sips -z 824 824 build/icon-1024.png --out build/icon-1024.png >/dev/null
	sips --padToHeightWidth 1024 1024 build/icon-1024.png --out build/icon-1024.png >/dev/null
	for s in 16 32 128 256 512; do \
		sips -z $$s $$s build/icon-1024.png --out build/AppIcon.iconset/icon_$${s}x$${s}.png >/dev/null; \
		d=$$((s*2)); sips -z $$d $$d build/icon-1024.png --out build/AppIcon.iconset/icon_$${s}x$${s}@2x.png >/dev/null; \
	done
	iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns

# The layers of the About panel's icon introduction: the base, the glyph's shapes and the shadow
# each stroke casts, drawn by Icon Composer from the glyph's parts (Tools/MakeGlyph.swift) and
# taken apart by Tools/MakeIntroLayers.swift; without Xcode, the copies kept in Assets/Icon/intro
# (make icon-files) are used. Placed like the flat icon, in the central 824 points.
build/intro/intro-base.png: Assets/Icon/Difform.icon/icon.json Assets/Icon/Difform.icon/Assets/glyph.png Assets/Icon/Difform-glyph-interlaced.svg Tools/MakeGlyph.swift Tools/MakeIntroLayers.swift
	mkdir -p build/intro build/glyph-parts
	if [ -x "$(ICTOOL)" ]; then \
		swift Tools/MakeGlyph.swift Assets/Icon/Difform-glyph-interlaced.svg build/glyph-parts/glyph.png build/glyph-parts >/dev/null && \
		swift -O Tools/MakeIntroLayers.swift "$(ICTOOL)" Assets/Icon/Difform.icon build/glyph-parts build/intro; \
	else cp Assets/Icon/intro/intro-*.png build/intro/; fi
	for f in build/intro/intro-*.png; do \
		sips -z 824 824 $$f --out $$f >/dev/null && sips --padToHeightWidth 1024 1024 $$f --out $$f >/dev/null; \
	done

# The app icon as PNG files to share, in its default look. The SVGs are the owner's drawings
# and are never overwritten.
icon-files: Assets/Icon/Difform.icon/icon.json Assets/Icon/Difform.icon/Assets/glyph.png
	"$(ICTOOL)" Assets/Icon/Difform.icon --export-image --output-file Assets/Icon/Difform-1024.png \
		--platform macOS --rendition Default --width 1024 --height 1024 --scale 1 >/dev/null
	"$(ICTOOL)" Assets/Icon/Difform.icon --export-image --output-file Assets/Icon/Difform-8192.png \
		--platform macOS --rendition Default --width 1024 --height 1024 --scale 8 >/dev/null
	mkdir -p build/glyph-parts
	swift Tools/MakeGlyph.swift Assets/Icon/Difform-glyph-interlaced.svg build/glyph-parts/glyph.png build/glyph-parts >/dev/null
	swift -O Tools/MakeIntroLayers.swift "$(ICTOOL)" Assets/Icon/Difform.icon build/glyph-parts Assets/Icon/intro

# The document icons of .dre and .difform (Assets/Icon/Documents), drawn with Core Graphics.
doc-icons:
	swift Tools/MakeDocIcons.swift Assets/Icon/Documents

# The vector copies of the icon's six looks (Assets/Icon/Difform-icon-<look>.svg), rewritten from
# Icon Composer's renders by Tools/MakeIconSVG.swift. The number after each look is its glyph
# shadow's opacity, the one whose drawing comes closest to the render (measured on 2026-12-01).
ICON_LOOKS := light:Default:0.3:light dark:Dark:0.3:dark clear-light:ClearLight:0:clear,_light \
	clear-dark:ClearDark:0.2:clear,_dark tinted-light:TintedLight:0:tinted,_light tinted-dark:TintedDark:0.1:tinted,_dark
icon-svg:
	mkdir -p build/icon-svg
	swiftc -O Tools/MakeIconSVG.swift -o build/icon-svg/make-icon-svg
	for entry in $(ICON_LOOKS); do \
		set -- $$(echo $$entry | tr ':' ' '); \
		"$(ICTOOL)" Assets/Icon/Difform.icon --export-image --output-file build/icon-svg/$$1.png \
			--platform macOS --rendition $$2 --width 1024 --height 1024 --scale 1 >/dev/null || exit 1; \
		build/icon-svg/make-icon-svg build/icon-svg/$$1.png Assets/Icon/Difform-icon-$$1.svg \
			Assets/Icon/Difform-icon-$$1.svg "Difform icon, $$(echo $$4 | tr '_' ' ')" $$3 || exit 1; \
	done

# The icon's glyph, drawn with Core Graphics from the shapes and interlace of the
# owner's Assets/Icon/Difform-glyph-interlaced.svg (an SVG renderer clipped the shadows).
glyph:
	swift Tools/MakeGlyph.swift Assets/Icon/Difform-glyph-interlaced.svg Assets/Icon/Difform.icon/Assets/glyph.png

# The Mac App Store edition: sandboxed, without the agent connector, the command line tool or
# Git setup (compiled with -D APPSTORE, in its own build folder), bundle id
# com.roccobot.macos.difform. Signed ad hoc with its entitlements, to try the sandbox here;
# AppStore.md says how to sign it and send it to Apple.
APPSTORE_APP := build/AppStore/Difform.app
appstore: shared
	DIFFORM_APPSTORE=1 swift build -c $(CONFIG) --arch arm64 --scratch-path .build-appstore -Xswiftc -DAPPSTORE --product Difform
	# The shared parts and the Store's own executable: no helpers (the command line tool and the
	# agent connector), no agent menu bar icon, no Sparkle, which the Store does not allow.
	rm -rf "$(APPSTORE_APP)"
	mkdir -p "$(APPSTORE_APP)/Contents"
	ditto "$(SHARED)" "$(APPSTORE_APP)/Contents"
	mkdir -p "$(APPSTORE_APP)/Contents/MacOS"
	cp "$$(DIFFORM_APPSTORE=1 swift build -c $(CONFIG) --arch arm64 --scratch-path .build-appstore --show-bin-path)/Difform" "$(APPSTORE_APP)/Contents/MacOS/Difform"
	if otool -L "$(APPSTORE_APP)/Contents/MacOS/Difform" | grep -q Sparkle; then echo "The App Store edition links Sparkle." >&2; exit 1; fi
	-/usr/libexec/PlistBuddy -c "Delete :SUFeedURL" "$(APPSTORE_APP)/Contents/Info.plist"
	-/usr/libexec/PlistBuddy -c "Delete :SUPublicEDKey" "$(APPSTORE_APP)/Contents/Info.plist"
	-/usr/libexec/PlistBuddy -c "Delete :SUAllowsPackageUpdates" "$(APPSTORE_APP)/Contents/Info.plist"
	/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.roccobot.macos.difform" "$(APPSTORE_APP)/Contents/Info.plist"
	-/usr/libexec/PlistBuddy -c "Add :LSApplicationCategoryType string public.app-category.developer-tools" "$(APPSTORE_APP)/Contents/Info.plist"
	-/usr/libexec/PlistBuddy -c "Add :ITSAppUsesNonExemptEncryption bool false" "$(APPSTORE_APP)/Contents/Info.plist"
	codesign --force --sign - --entitlements Resources/AppStore.entitlements --options runtime "$(APPSTORE_APP)"
	@echo "Built $(APPSTORE_APP)"

# The Mac App Store package for Transporter (Tools/appstore-pkg.sh): signed with Apple Distribution
# and the Mac App Store profile, from a tree with nothing uncommitted. AppStore.md has the steps.
appstore-pkg: appstore
	Tools/appstore-pkg.sh

# The full version for the download page: signed with the Developer ID certificate (hardened
# runtime), notarized by Apple with the notarytool profile difform-notary, stapled and zipped in
# build/Release. Release.md has the one-time setup and how to publish it on GitHub.
DEVELOPER_ID ?= Developer ID Application: Rocco Casadei (J6SM3AC6V9)
NOTARY_PROFILE ?= difform-notary
VERSION = $(shell /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
release: app
	mkdir -p build/Release
	rsync -a --delete "$(APP)/" build/Release/Difform.app/
	$(call sign_sparkle,codesign --force --timestamp --options runtime --sign "$(DEVELOPER_ID)",build/Release/Difform.app/Contents)
	codesign --force --timestamp --options runtime --sign "$(DEVELOPER_ID)" build/Release/Difform.app/Contents/Helpers/difform
	codesign --force --timestamp --options runtime --sign "$(DEVELOPER_ID)" build/Release/Difform.app/Contents/Helpers/difform-mcp
	codesign --force --timestamp --options runtime --sign "$(DEVELOPER_ID)" build/Release/Difform.app
	ditto -c -k --keepParent build/Release/Difform.app build/Release/Difform-$(VERSION).zip
	xcrun notarytool submit build/Release/Difform-$(VERSION).zip --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple build/Release/Difform.app
	ditto -c -k --keepParent build/Release/Difform.app build/Release/Difform-$(VERSION).zip
	# The appcast entry for the site (Release.md): the zip signed with the EdDSA key (SPARKLE_KEY),
	# the signature Sparkle checks before it installs an update.
	python3 Tools/appcast_item.py "$(VERSION)" "$$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' Resources/Info.plist)" \
		"$$($(SPARKLE_BIN)/sign_update $(SPARKLE_KEY) build/Release/Difform-$(VERSION).zip)" > build/Release/appcast-item.xml
	@echo "Ready: build/Release/Difform-$(VERSION).zip and build/Release/appcast-item.xml"

test:
	swift test

install: app
	rm -rf /Applications/Difform.app
	cp -R "$(APP)" /Applications/Difform.app
	-/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Difform.app

clean:
	rm -rf .build build
