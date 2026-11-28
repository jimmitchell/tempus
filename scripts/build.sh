#!/bin/zsh
# Build Tempus.saver and Tempus Preview.app into build/<Configuration>/.
# Usage: scripts/build.sh [Debug|Release]
set -euo pipefail
cd "${0:A:h}/.."

configuration="${1:-Debug}"

if command -v xcodegen >/dev/null; then
    xcodegen generate --quiet
elif [[ ! -d Tempus.xcodeproj ]]; then
    echo "Tempus.xcodeproj is missing; install XcodeGen (brew install xcodegen)." >&2
    exit 1
fi

for target in Tempus TempusPreview; do
    xcodebuild -project Tempus.xcodeproj \
        -target "$target" \
        -configuration "$configuration" \
        SYMROOT="$PWD/build" \
        -quiet build
done

echo "Built build/$configuration/Tempus.saver"
echo "Built build/$configuration/Tempus Preview.app"
