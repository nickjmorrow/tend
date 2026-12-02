#!/bin/sh
# Renders design/tend-plate.svg into the iOS and Mac app icon sets. Usage: scripts/make-icons.sh
set -e
root="$(cd "$(dirname "$0")/.." && pwd)"
svg="$root/design/tend-plate.svg"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
tmp="$(mktemp -d)"
ios="$root/App/iOS/Assets.xcassets/AppIcon.appiconset"
mac="$root/App/Mac/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$ios" "$mac"
shot() { "$chrome" --headless --disable-gpu --hide-scrollbars --default-background-color=00000000 \
  --window-size=1024,1024 --screenshot="$2" "file://$1" >/dev/null 2>&1; }

# iOS: the square plate, no alpha (the system rounds it).
echo "<body style='margin:0'><img src='file://$svg' width=1024 height=1024 style='display:block'>" > "$tmp/ios.html"
shot "$tmp/ios.html" "$tmp/ios.png"
sips -s format jpeg -s formatOptions 100 "$tmp/ios.png" --out "$tmp/ios.jpg" >/dev/null
sips -s format png "$tmp/ios.jpg" --out "$ios/icon-1024.png" >/dev/null
echo '{"images":[{"filename":"icon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' > "$ios/Contents.json"

# Mac: an 824 px tile, radius 185, centred on a 1024 canvas with a soft shadow.
echo "<body style='margin:0;background:transparent'><img src='file://$svg' width=824 height=824 style='display:block;margin:100px;border-radius:185px;box-shadow:0 12px 24px rgba(0,0,0,.32)'>" > "$tmp/mac.html"
shot "$tmp/mac.html" "$tmp/mac.png"
images=""
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    px=$((size * scale))
    sips -z $px $px "$tmp/mac.png" --out "$mac/icon-$size@${scale}x.png" >/dev/null
    images="$images{\"filename\":\"icon-$size@${scale}x.png\",\"idiom\":\"mac\",\"scale\":\"${scale}x\",\"size\":\"${size}x${size}\"},"
  done
done
echo "{\"images\":[${images%,}],\"info\":{\"author\":\"xcode\",\"version\":1}}" > "$mac/Contents.json"
for d in "$root/App/iOS/Assets.xcassets" "$root/App/Mac/Assets.xcassets"; do
  echo '{"info":{"author":"xcode","version":1}}' > "$d/Contents.json"
done
rm -rf "$tmp"
echo "icons written"
