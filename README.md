# Sotto

Sotto is a voice assistant for Apple silicon Macs running macOS 14 or later. It lives near the camera notch and can run commands, dictate text, and answer questions with an optional model.

## Build

Install Apple Command Line Tools. In the project folder, run `chmod +x build.sh dependencies.sh test-audio.sh`, then `./build.sh`. Open `Mac/Sotto.app`. The app is signed for local use; rebuilding may require permissions again.

## Use

Hover at the bottom edge of the camera notch, then click to enable voice input. Allow Microphone and Speech Recognition when prompted.

Click the expanded notch and speak. Click again to finish early.

To dictate, enable typing permissions in Sotto's waveform menu under Settings > Typing permissions. Click a text field, hold fn, speak, and release.

Try "Open github.com", "Set a five-minute timer", or "What's on my calendar today?" Some commands need additional permissions.

## Privacy and models

On-device speech recognition is the default. Sotto does not save audio. History and dictionary files stay on your Mac; history can be paused or cleared in Settings.

For open-ended questions, choose an optional provider under Settings > Agent. The provider receives the current request and up to three previous exchanges.
