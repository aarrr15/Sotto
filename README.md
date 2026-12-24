# Sotto

Sotto is a voice assistant for Mac that lives in the notch. Open apps and websites, dictate, set timers, and more.

## Installation

### Requirements
* An **Apple silicon Mac** (M1, M2, M3, etc.)
* **macOS 14 (Sonoma)** or later

### Build from Source

1. **Download Sotto**

   [Download ZIP](https://github.com/aarrr15/Sotto/archive/refs/heads/main.zip) and unzip the folder in Downloads.

2. **Open Terminal**

   Press `Command + Space`, search for Terminal, and open it.

3. **Navigate to the Sotto folder**

   ```bash
   cd ~/Downloads/Sotto-main
   ```

4. **Install Apple's Command Line Tools**

   Skip this step if you already have developer tools installed.

   ```bash
   xcode-select --install
   ```

   Wait for the installation to finish before continuing.

5. **Build Sotto**

   ```bash
   chmod +x build.sh
   ./build.sh
   ```

6. **Launch Sotto**

   ```bash
   open Mac/Sotto.app
   ```

7. **Grant Permissions**

   Allow Microphone and Speech Recognition access when prompted.

You're ready to use Sotto!


## Try it

Say "Open github.com", "Switch to Spotify", or "Set a five-minute timer".

Hold Fn, speak, and release to ask Sotto or give a command. To dictate into a text field, choose Start or finish dictation from the waveform menu.

For open-ended questions, choose a provider in Settings → Agent. Open Settings from the waveform icon in the menu bar.
