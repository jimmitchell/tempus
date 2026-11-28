#!/bin/zsh
# Builds a signed, notarized Tempus.saver and publishes it as a GitHub release.
#
#     make release                 # build, notarize, and publish
#     make dist                    # build and notarize only (no tag, no release)
#
# The version comes from MARKETING_VERSION in project.yml. To ship a new
# version, bump it there, commit, and run `make release`.
#
# Requirements:
# - A "Developer ID Application" certificate in your keychain
# - A notarytool keychain profile (see NOTARY_PROFILE below), created with:
#     xcrun notarytool store-credentials <profile-name>
# - gh, logged in with access to this repository

set -euo pipefail
cd "${0:A:h}/.."

: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to your notarytool keychain profile name}"
TEAM_ID="${TEAM_ID:-77X7425ATW}"
PUBLISH="${PUBLISH:-1}"

VERSION=$(sed -nE 's/^ *MARKETING_VERSION: *"?([^"]+)"?$/\1/p' project.yml | head -n 1)
BUILD_NUMBER=$(git rev-list --count HEAD)
TAG="v$VERSION"
OUT="build/release"
SAVER="$OUT/Build/Products/Release/Tempus.saver"
DIST="build/dist"
ZIP="$DIST/Tempus-$VERSION.zip"

step() { print -P "%B==> $1%b"; }
fail() { print -u2 "error: $1"; exit 1; }

[[ -n "$VERSION" ]] || fail "couldn't read MARKETING_VERSION from project.yml"

if [[ "$PUBLISH" == 1 ]]; then
    step "Checking the repository"
    [[ -z "$(git status --porcelain)" ]] || fail "commit or stash your changes first"
    [[ "$(git symbolic-ref --short HEAD)" == main ]] || fail "release from main"
    if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
        fail "$TAG already exists; bump MARKETING_VERSION in project.yml"
    fi
fi

step "Building Tempus $VERSION ($BUILD_NUMBER)"
rm -rf "$OUT" "$DIST"
xcodebuild -project Tempus.xcodeproj -scheme Tempus -configuration Release \
    -derivedDataPath "$OUT" \
    ONLY_ACTIVE_ARCH=NO \
    MARKETING_VERSION="$VERSION" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY="Developer ID Application" \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    ENABLE_HARDENED_RUNTIME=YES \
    OTHER_CODE_SIGN_FLAGS="--timestamp" \
    clean build | grep -E "error:|warning:|BUILD" || true
[[ -d "$SAVER" ]] || fail "build failed"

step "Checking the signature"
codesign --verify --strict --deep --verbose=2 "$SAVER"
details=$(codesign -dvv "$SAVER" 2>&1)
grep -q "Authority=Developer ID Application" <<< "$details" || fail "not signed with Developer ID"
grep -q "flags=.*runtime" <<< "$details" || fail "hardened runtime is off"
grep -q "Timestamp=" <<< "$details" || fail "signature has no secure timestamp"
print "Architectures: $(lipo -archs "$SAVER/Contents/MacOS/Tempus")"

step "Notarizing (this usually takes a few minutes)"
mkdir -p "$DIST"
ditto -c -k --keepParent "$SAVER" "$DIST/notarize.zip"
result=$(xcrun notarytool submit "$DIST/notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json)
rm -f "$DIST/notarize.zip"
submission=$(plutil -extract id raw - <<< "$result")
notary_status=$(plutil -extract status raw - <<< "$result")
if [[ "$notary_status" != Accepted ]]; then
    xcrun notarytool log "$submission" --keychain-profile "$NOTARY_PROFILE" || true
    fail "notarization finished with status: $notary_status"
fi

step "Stapling the notarization ticket"
xcrun stapler staple "$SAVER"
xcrun stapler validate "$SAVER"
spctl --assess --type open --context context:primary-signature --verbose=2 "$SAVER"

step "Packaging $ZIP"
ditto -c -k --keepParent "$SAVER" "$ZIP"
shasum -a 256 "$ZIP"

if [[ "$PUBLISH" != 1 ]]; then
    print "\nDone. Notarized build: $ZIP"
    exit 0
fi

step "Publishing $TAG on GitHub"
git push origin main
git tag -a "$TAG" -m "Tempus $VERSION"
git push origin "$TAG"
notes=$(cat <<NOTES
A minimalist analog clock that floats slowly across all of your displays.

**Install:** download **Tempus-$VERSION.zip**, unzip it, and double-click **Tempus.saver**. Then choose Tempus in System Settings > Screen Saver. Click **Options** there to set the clock's size and speed.

Requires macOS 13 or later. Signed with Developer ID and notarized by Apple.
NOTES
)
gh release create "$TAG" "$ZIP" --title "Tempus $VERSION" --notes "$notes" --verify-tag
print "\nReleased: $(gh release view "$TAG" --json url -q .url)"
