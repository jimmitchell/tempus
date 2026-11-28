BUILD_DIR := build
PRODUCT := $(BUILD_DIR)/Build/Products/Release/Tempus.saver
INSTALL_DIR := $(HOME)/Library/Screen Savers
PREVIEW := $(BUILD_DIR)/tempus-preview

.PHONY: project build test preview install uninstall dist release clean

# Regenerate Tempus.xcodeproj from project.yml (needs XcodeGen).
project:
	xcodegen generate

build:
	xcodebuild -project Tempus.xcodeproj -scheme Tempus -configuration Release \
		-derivedDataPath $(BUILD_DIR) ONLY_ACTIVE_ARCH=NO build | tail -n 3

test:
	xcodebuild -project Tempus.xcodeproj -scheme Tempus -derivedDataPath $(BUILD_DIR) test | tail -n 20

# Run the screensaver full-screen on every display. Any key or click quits.
preview: build
	swiftc -swift-version 6 -O Tools/preview.swift -o $(PREVIEW)
	$(PREVIEW) "$(PRODUCT)"

# Copy into ~/Library/Screen Savers and restart the host process so macOS
# loads the new build instead of a cached one.
install: build
	rm -rf "$(INSTALL_DIR)/Tempus.saver"
	mkdir -p "$(INSTALL_DIR)"
	cp -R "$(PRODUCT)" "$(INSTALL_DIR)/"
	@killall legacyScreenSaver 2>/dev/null || true
	@echo "Installed. Choose Tempus in System Settings > Screen Saver."

# Signed, notarized build in build/dist, without publishing.
# Needs NOTARY_PROFILE=<your notarytool profile>.
dist:
	PUBLISH=0 scripts/release.sh

# Build, notarize, tag, and publish a GitHub release for the version in
# project.yml. Needs NOTARY_PROFILE=<your notarytool profile>.
release:
	scripts/release.sh

uninstall:
	rm -rf "$(INSTALL_DIR)/Tempus.saver"

clean:
	rm -rf $(BUILD_DIR)
