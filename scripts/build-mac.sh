#!/bin/sh
# Generates the Xcode project, builds the Mac app and installs it in /Applications. Usage: scripts/build-mac.sh [Debug|Release]
set -e
config="${1:-Release}"
cd "$(dirname "$0")/../App"
xcodegen generate --quiet
log="build.noindex/build.log"
mkdir -p build.noindex
if ! xcodebuild -project Tend.xcodeproj -scheme Tend -configuration "$config" -destination 'platform=macOS' \
  -derivedDataPath build.noindex build > "$log" 2>&1; then
  grep -E "error:" "$log" | head -20
  echo "build failed; full log: App/$log"
  exit 1
fi
app="build.noindex/Build/Products/$config/Tend.app"
pkill -x Tend 2>/dev/null || true
rm -rf /Applications/Tend.app
cp -R "$app" /Applications/Tend.app
echo "installed: /Applications/Tend.app"
