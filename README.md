# Sotto

Sotto is a notch assistant for Apple silicon Macs running macOS 14 or later. Open **Mac/Sotto.app**. At rest the notch stays inside the menu bar, with a soft shadow beneath it. With the lid closed, look at the top center of the external display.

## First conversation

1. Pause at the lower edge of the camera notch until it expands. Click the prompt to enable voice input. Allow Microphone and Speech Recognition when macOS asks.
2. Hover over the notch, click the expanded panel and say “What time is it?” Sotto finishes after a pause. Click again to finish sooner. The result and elapsed processing time appear for about four seconds. Click the result to dismiss it and stop speech.
3. For hold-to-talk, go to the menu-bar waveform → Settings → Typing permissions. Enable Sotto for the apps where you want to dictate. If the shortcut still does not work, quit Sotto from the waveform menu and reopen it.
4. Hold **⌘ Command** by itself, wait for “Release Command to run”, speak, then release the key. Press Esc before releasing to cancel. The waveform menu also offers voice input, History, Settings, and Quit.

Sotto listens only during a recording. Saying its name alone does not turn on the microphone. The recording limit is 59 seconds. Commands use English. Dictation has its own language picker. Routine commands run without a language model.

## Dictating and editing

Click in another app’s text field. Hold **fn**, speak and release. Double-tap fn for hands-free dictation, then tap fn once to finish. You can also use **Start or finish dictation** in the waveform menu. With Insert at cursor on, Sotto writes to the focused field in the app where you began. Web editors that decline direct editing may use an automatic Paste command. Sotto restores the previous clipboard unless it changed in the meantime.

On macOS 27.3 or later, open **System Settings → Privacy & Security → System & App Protection Override**. Add Sotto and choose **Choose Apps**. Select only the apps you want Sotto to control. Ask First prompts for permission. Always allows ongoing access to that app. On earlier releases, look for Accessibility or Device Control and Data Access. Granting access allows Sotto to read and change the selected apps.

If the field is unavailable, place the cursor where you want the words and select **Insert Last Dictation** in Sotto’s waveform menu. The last transcript remains in memory until it is replaced, cleared or Sotto quits. Turning off Insert at cursor deliberately selects clipboard-only mode.
If macOS uses the Globe key, use the menu instead.

Select text in another app and say “Read this”, “Clean this up”, “Title case” or “Make this uppercase”. Add custom spellings and snippets under Dictation.

## Commands from the reference

| Say | Result |
| --- | --- |
| “Open github.com” | Opens the HTTPS site in your default browser. |
| “Switch to Spotify” | Opens or activates the installed app. |
| “What song is currently playing on Spotify?” | Reads the current track and artist from Spotify. |
| “Skip the current song” | Requests the next Spotify track and checks its name. |
| “Play [song] on Spotify” | Opens Spotify search for the requested track. |
| “What is on my calendar for today?” | Lists today’s events in chronological order. |

Spotify playback commands require the Spotify desktop app to be running and macOS Automation permission. Calendar access is requested on the first calendar command. Sotto reads events without changing them. The notch shows two lines, and the latest full answer is available in Agent. Calendar event details are omitted from saved History. Turn off **Speak replies** before asking about private events in a shared space.

## Commands and conversation

Try “Open Notes”, “Search for lunar eclipses”, “Map of Kyoto”, “Set a five-minute timer”, “Cancel timer”, “Take a note, buy tea”, “Draft an email thanks for the update” or “Show history”. Web queries open in Google and map requests open in Apple Maps. Drafts open in your default mail app for review. Notes are plain text files in the Notes subfolder of Sotto’s support directory. A timer lasts only while the app runs.

For open-ended questions, choose one optional provider in **Settings → Agent**.

- **Apple on-device AI** needs Apple Intelligence and the Foundation Models CLI on a supported system. The CLI requires an administrator to review and accept Apple's terms for this Mac. Sotto never accepts them for you.
- **Ollama** needs a running local server at 127.0.0.1 on port 11434. Enter the name of an installed local model.

Both providers receive the current request and up to three previous AI exchanges. For an AI request containing “this”, the app can include up to 2,500 characters selected in the active app. Forget conversation clears this context. AI replies are text only. Built-in commands run independently of AI.

## Privacy and builds

On-device recognition is the default and requires an available speech model. Disabling this setting allows Apple Speech to process audio online. Sotto does not save audio. History and dictionary files are plain JSON in ~/Library/Application Support/Sotto. History can be paused or cleared in Settings. Clearing it leaves notes intact.

The app is ad-hoc signed for local use. It does not install itself or register for login. Rebuilding may require granting permissions again. With Apple Command Line Tools installed, run ./build.sh here to run the checks, compile, build the icon, sign, and verify the app.
