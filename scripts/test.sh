#!/bin/zsh
# Run the tests for the clock's path, layout and settings.
# Usage: scripts/test.sh
set -euo pipefail
cd "${0:A:h}/.."

if command -v xcodegen >/dev/null; then
    xcodegen generate --quiet
fi

xcodebuild -project Tempus.xcodeproj \
    -scheme TempusTests \
    -destination "platform=macOS" \
    -derivedDataPath build/DerivedData \
    -quiet test
echo "Tests passed"
