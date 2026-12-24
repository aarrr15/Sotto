#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${SOTTO_OUTPUT:-Mac/Sotto.app}"
mkdir -p .build/cache "$app/Contents/"{MacOS,Resources}
compiler=(xcrun swiftc -swift-version 5 -target arm64-apple-macos14 -module-cache-path .build/cache)
"${compiler[@]}" Sources/Logic.swift Tests/Checks.swift -o .build/checks
.build/checks
./dependencies.sh
framework=.build/deps/build-apple/whisper.xcframework/macos-arm64_x86_64
mkdir -p "$app/Contents/Frameworks"
ditto "$framework/whisper.framework" "$app/Contents/Frameworks/whisper.framework"
codesign --force --sign - "$app/Contents/Frameworks/whisper.framework"
cp .build/deps/model.bin .build/deps/LICENSE-* "$app/Contents/Resources/"
"${compiler[@]}" Sources/*.swift -F "$framework" -framework whisper -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' -o ".build/Sotto"
if [ -f Icon.swift ]; then
  "${compiler[@]}" Icon.swift -o .build/icon
  .build/icon
  cp .build/Voice.icns "$app/Contents/Resources/Voice.icns"
fi
cp Info.plist "$app/Contents/"
cp ".build/Sotto" "$app/Contents/MacOS/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
