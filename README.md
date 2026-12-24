# Sotto

Sotto is a voice assistant for Mac that lives in the notch. Open apps and websites, dictate, set timers, and more.

## Installation

### Requirements
* An **Apple silicon Mac** (M1, M2, M3, etc.)
* **macOS 14 (Sonoma)** or later

### Build from Source

1. **Clone the repository** (or click **Code > Download ZIP** and unzip the folder):
   ```bash
   git clone https://github.com
   cd Sotto
   ```

2. **Install Apple's Command Line Tools** *(skip if you already have Xcode or developer tools installed)*:
   ```bash
   xcode-select --install
   ```

3. **Build the app:**
   ```bash
   ./build.sh
   ```
   *(If you encounter a permission error, run `chmod +x build.sh` first.)*

4. **Launch Sotto:**
   ```bash
   open Mac/Sotto.app
   ```

5. **Grant Permissions:**
   Hover over your Mac's notch and click the panel. Allow **Microphone** and **Speech Recognition** access when prompted.


## Try it

Say "Open github.com", "Switch to Spotify", or "Set a five-minute timer".

Hold Fn, speak, and release to ask Sotto or give a command. To dictate into a text field, choose Start or finish dictation from the waveform menu.

For open-ended questions, choose a provider in Settings → Agent. Open Settings from the waveform icon in the menu bar.
