#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
bin="$(swift build -c release --show-bin-path)"
mkdir -p dist
stage="$(mktemp -d "$PWD/.build/package.XXXXXX")"
app="$stage/AppleSigner.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$stage/AppIcon.iconset"
swiftc Sources/AppleSigner/Mark.swift Scripts/Icon.swift -o "$stage/icon"
"$stage/icon" "$stage/AppIcon.iconset"
iconutil -c icns "$stage/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
cp "$bin/AppleSigner" "$app/Contents/MacOS/"
cp Scripts/Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
if [[ -e dist/AppleSigner.app ]]; then
  if pgrep -f -x "$PWD/dist/AppleSigner.app/Contents/MacOS/AppleSigner" >/dev/null; then
    echo "Quit the running build of AppleSigner before replacing it." >&2
    exit 1
  fi
  mv dist/AppleSigner.app "$stage/previous.app"
fi
mv "$app" dist/AppleSigner.app
echo "$PWD/dist/AppleSigner.app"
