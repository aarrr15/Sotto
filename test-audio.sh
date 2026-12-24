#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
framework=.build/deps/build-apple/whisper.xcframework/macos-arm64_x86_64
xcrun swiftc -O -swift-version 5 -target arm64-apple-macos14 -module-cache-path .build/cache -F "$framework" -framework whisper -Xlinker -rpath -Xlinker "$PWD/$framework" Sources/Audio.swift Tests/Transcription.swift -o .build/transcription
if [[ ! -s .build/probe.aiff ]]; then
    /usr/bin/say -v Samantha -o .build/probe.aiff "The quick brown fox jumps over the lazy dog."
fi
afconvert -f WAVE -d LEI16@48000 -c 1 .build/probe.aiff .build/probe.wav
.build/transcription .build/probe.wav .build/deps/model.bin
