#!/bin/bash
set -euo pipefail
mkdir -p .build/deps
cd .build/deps
get() {
  if [ ! -s "$1" ]; then curl -fsSL --retry 2 "$2" -o "$1"; fi
}
get whisper.zip https://github.com/ggml-org/whisper.cpp/releases/download/v1.7.6/whisper-v1.7.6-xcframework.zip
get model.bin 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en-q5_1.bin?download=true'
echo '9fcb28106d0b94a525e59bec057e35b57033195ac7408d7e1ab8e4b597cdfeb5  whisper.zip' | shasum -a 256 -c -
echo '4baf70dd0d7c4247ba2b81fafd9c01005ac77c2f9ef064e00dcf195d0e2fdd2f  model.bin' | shasum -a 256 -c -
unzip -qo whisper.zip 'build-apple/whisper.xcframework/macos-arm64_x86_64/*'
get LICENSE-whisper.cpp https://raw.githubusercontent.com/ggml-org/whisper.cpp/v1.7.6/LICENSE
get LICENSE-Whisper https://raw.githubusercontent.com/openai/whisper/main/LICENSE
