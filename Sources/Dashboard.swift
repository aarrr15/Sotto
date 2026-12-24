import SwiftUI
import Speech
import AVFoundation

struct Dashboard: View {
    @ObservedObject var model: Model
    @ObservedObject var input: VoiceInput
    @State private var hovered: Page?
    @State private var search = ""
    @State private var app = "All apps"
    @State private var filter = "All modes"
    @State private var phrase = ""
    @State private var replacement = ""
    @State private var confirm = false
    @State private var editing: UUID?
    @State private var pins = false
    var body: some View {
        HStack(spacing: 0) {
            sidebar
            ScrollView {
                VStack(alignment: .leading, spacing: 21) {
                    HStack {
                        Text(model.page.rawValue).font(.system(size: 21, weight: .bold))
                        Spacer()
                        if let end = model.timerEnd {
                            Image(systemName: "timer")
                            Text(end, style: .timer).monospacedDigit().fixedSize()
                            Button { model.run("Cancel timer") } label: { Image(systemName: "xmark.circle.fill") }.help("Cancel timer")
                        }
                    }
                    switch model.page {
                    case .home: home
                    case .history: history
                    case .agent: agent
                    case .dictation: dictation
                    case .settings: settings
                    }
                }.frame(maxWidth: 810, alignment: .leading).padding(.horizontal, 44).padding(.top, 41).padding(.bottom, 34)
                    .frame(maxWidth: .infinity)
            }.id(model.page).background(Color.paper, in: RoundedRectangle(cornerRadius: 16))
        }
        .background(LinearGradient(colors: [Color(rgb: 0xcde4ea), Color(rgb: 0xe3e4e6), Color(rgb: 0xdfe2e5)],
                                   startPoint: .topLeading, endPoint: UnitPoint(x: 0.21, y: 0.73)))
        .ignoresSafeArea().font(.system(size: 14)).foregroundStyle(Color.ink)
        .preferredColorScheme(.light).environment(\.colorScheme, .light).tint(.blue).buttonStyle(.plain)
        .frame(minWidth: 890, minHeight: 560)
        .onChange(of: model.page) { _, page in if page == .settings { input.refresh() } }
    }

    var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Wordmark()
                Text("LOCAL").font(.system(size: 9, weight: .semibold)).tracking(0.7).foregroundStyle(Color.muted)
                    .padding(.horizontal, 6).padding(.vertical, 3).background(.white.opacity(0.4), in: Capsule())
            }.padding(.leading, 9).padding(.bottom, 14)
            ForEach(Page.allCases, id: \.self) { page in
                let active = model.page == page
                Button { model.page = page } label: {
                    HStack(spacing: 13) {
                        Image(systemName: page.icon).font(.system(size: 16)).frame(width: 19)
                        Text(page.rawValue).fontWeight(active ? .semibold : .regular)
                        Spacer()
                    }.foregroundStyle(active ? Color.ink : Color(rgb: 0x50555b)).padding(.leading, 15).frame(height: 40)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.46))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.5)))
                                    .shadow(color: .black.opacity(0.12), radius: 1.5, y: 2)
                            } else if hovered == page { RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.25)) }
                        }.contentShape(Rectangle())
                }.onHover { hovered = $0 ? page : nil }
            }
            Spacer()
            Button { model.page = .settings } label: {
                HStack(spacing: 10) {
                    Image(systemName: input.ready ? "waveform" : "mic.badge.plus").font(.system(size: 16))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(input.ready ? "Voice ready" : "Voice setup").font(.system(size: 12, weight: .semibold))
                        Text(input.ready ? (model.local ? "On-device speech" : "Apple Speech") : "Permissions")
                            .font(.system(size: 11)).foregroundStyle(Color.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption2)
                }.padding(12).background(.white.opacity(0.38), in: RoundedRectangle(cornerRadius: 11))
            }
        }.padding(.horizontal, 12).padding(.top, 38).padding(.bottom, 15).frame(width: 211)
    }

    @ViewBuilder var home: some View {
        HStack {
            VStack(alignment: .leading, spacing: 10) {
                Text(input.mode != nil ? "Listening…" : input.ready ? "Ready when you are" : "Welcome to Sotto")
                    .font(.system(size: 27, weight: .bold)).tracking(-0.8)
                Text(input.ready ? "Hold Fn to ask Sotto or control your Mac." : "Use your voice to type and control your Mac.")
                    .font(.system(size: 14)).foregroundStyle(Color(rgb: 0x45576b))
                if !input.ready {
                    Button("Enable voice input") { input.requestAccess() }.buttonStyle(Raised(dark: true)).padding(.top, 7)
                } else if !input.accessibility {
                    Button("Manage typing permissions") { input.settings("Accessibility") }.buttonStyle(Raised(dark: true)).padding(.top, 7)
                } else {
                    Button("Try a command") { model.page = .agent }.buttonStyle(Raised(dark: true)).padding(.top, 7)
                }
            }
            Spacer()
            Orb().padding(.trailing, 31)
        }.padding(.horizontal, 29).frame(height: 182).background(Sky())
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.7)))
        HStack(spacing: 16) {
            ForEach(Mode.allCases, id: \.self) { mode in
                Button { model.begin(mode) } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Image(systemName: mode.symbol).font(.system(size: 17)).frame(width: 32,height: 32).surface(9)
                            Text(mode == .agent ? "Agent Mode" : "Dictation Mode").fontWeight(.semibold)
                            Spacer()
                            if input.mode != nil { Text("Finish") }
                            else if model.shortcuts { Key(mode.shortcut) }
                        }
                        Text(mode == .dictate ? "Speak to type at your cursor." : "Ask your Mac to do something.")
                            .foregroundStyle(Color.muted).font(.system(size: 13))
                    }.padding(19).surface().contentShape(Rectangle())
                }
            }
        }
        if !model.latest.isEmpty {
            HStack {
                Text(model.latest).textSelection(.enabled)
                Spacer()
                copyButton(model.latest)
            }.padding(18).surface()
        }
        HStack {
            Text("Recent activity").font(.system(size: 16, weight: .semibold))
            Spacer()
            Button("View history  ›") { model.page = .history }.foregroundStyle(Color.muted).font(.system(size: 13))
        }.padding(.top, 5)
        if model.history.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "waveform").font(.system(size: 25, weight: .medium)).foregroundStyle(Color.muted)
                Text("Your dictations and commands will appear here.").foregroundStyle(Color.muted)
                Button("Try a typed command") { model.page = .agent }.buttonStyle(Raised())
            }.frame(maxWidth: .infinity).padding(.vertical, 24).surface()
        } else {
            ForEach(model.history.prefix(3)) { item in entry(item) }
        }
    }

    func copyButton(_ text: String) -> some View {
        Button { Editor.copy(text); model.show("Copied", seconds: 1.2) } label: {
            Image(systemName: "square.on.square").frame(width: 24, height: 24).surface(7)
        }.help("Copy")
    }
    func entry(_ item: Entry) -> some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 10) {
                if let identifier = item.bundle, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 22, height: 22)
                } else { Image(systemName: "waveform.circle.fill").font(.title2) }
                Text(item.app).fontWeight(.semibold)
                Spacer()
                Text(item.date, style: .relative).font(.caption).foregroundStyle(Color.muted).help(item.date.formatted())
                Button {
                    if let index = model.history.firstIndex(where: { $0.id == item.id }) { model.history[index].pinned.toggle() }
                } label: { Image(systemName: item.pinned ? "flag.fill" : "flag") }.help("Flag")
                Button { model.history.removeAll { $0.id == item.id } } label: { Image(systemName: "trash") }.help("Delete entry")
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 9) {
                    Label(item.mode.rawValue, systemImage: item.mode.symbol).font(.system(size: 13, weight: .semibold))
                    Text(item.text).foregroundStyle(Color.muted).textSelection(.enabled)
                    if !item.result.isEmpty { Text(item.result).textSelection(.enabled) }
                }
                Spacer()
                copyButton(item.result.isEmpty ? item.text : item.result)
            }
        }.padding(21).surface()
    }
    @ViewBuilder var history: some View {
        info("lock.fill", model.saveHistory ? "Saved on this Mac" : "History is paused",
             "Sotto keeps transcripts here. Audio recordings aren’t saved.")
        HStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.muted)
                TextField("Search history", text: $search)
            }.inputField()
            Picker("App", selection: $app) {
                Text("All apps").tag("All apps")
                ForEach(Set(model.history.map(\.app) + [app]).sorted().filter { $0 != "All apps" }, id: \.self) { Text($0) }
            }.labelsHidden().frame(width: 128)
            Picker("Mode", selection: $filter) {
                Text("All modes").tag("All modes")
                ForEach(Mode.allCases, id: \.rawValue) { Text($0.rawValue) }
            }.labelsHidden().frame(width: 114)
            Button { pins.toggle() } label: { Image(systemName: pins ? "flag.fill" : "flag") }.help("Flagged only")
        }
        let filtered = model.history.filter {
            (app == "All apps" || app == $0.app) && (filter == "All modes" || filter == $0.mode.rawValue)
                && (!pins || $0.pinned) && (search.isEmpty || ($0.text + " " + $0.result).localizedCaseInsensitiveContains(search))
        }
        if filtered.isEmpty {
            Text(model.history.isEmpty ? "No activity yet" : "No matching activity").foregroundStyle(Color.muted).frame(maxWidth: .infinity).padding(38).surface()
        } else {
            LazyVStack(spacing: 15) { ForEach(filtered) { item in entry(item) } }
        }
    }

    func info(_ symbol: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 16)).frame(width: 38,height: 38).surface(10)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).fontWeight(.semibold)
                Text(subtitle).font(.system(size: 13)).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }.padding(17).surface()
    }
    func line<Content: View>(_ title: String, _ detail: String = "", @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).fontWeight(.medium)
                if !detail.isEmpty { Text(detail).font(.system(size: 12)).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer()
            content()
        }.padding(.horizontal, 18).padding(.vertical, 14)
    }
    func toggle(_ title: String, _ detail: String, _ binding: Binding<Bool>) -> some View {
        line(title, detail) { Toggle(title, isOn: binding).labelsHidden().toggleStyle(.switch).controlSize(.small) }
    }
    @ViewBuilder var dictation: some View {
        info("mic.fill", "Ask Sotto anywhere", "Hold Fn while speaking. Release to run the command. Esc cancels.")
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Microphone check").fontWeight(.semibold)
                Spacer()
                Button(model.testActive && input.mode != nil ? "Finish test" : "Test microphone") { model.testMic() }
                    .buttonStyle(Raised())
            }
            if model.testActive && input.mode != nil {
                ProgressView(value: input.level)
                Text(input.transcript.isEmpty ? input.audioStatus : input.transcript)
            } else {
                Text(model.testResult.isEmpty ? "Say a short sentence. This check won’t type, run commands or save history." : model.testResult)
            }
            if !input.report.isEmpty { Text(input.report).font(.caption).foregroundStyle(Color.muted) }
        }.padding(16).surface()
        VStack(spacing: 0) {
            line("Language") {
                Picker("Language", selection: $model.language) {
                    ForEach(SFSpeechRecognizer.supportedLocales().map(\.identifier).sorted(), id: \.self) { id in
                        Text(Locale.current.localizedString(forIdentifier: id) ?? id).tag(id)
                    }
                }.labelsHidden().frame(width: 225)
            }
            Divider()
            toggle("Smart punctuation", "Let Apple Speech add punctuation.", $model.punctuation)
            Divider()
            toggle("Clean up English dictation", "Remove filler words like “um” and “uh”.", $model.cleanup)
            Divider()
            toggle("Insert at cursor", "Automatically type in the active app. Turn off for clipboard only.", $model.automatic)
        }.surface()
        Text("Dictionary & snippets").font(.system(size: 16, weight: .semibold))
        VStack(alignment: .leading, spacing: 13) {
            Text("Replace a spoken phrase with a name, spelling, or block of text.").foregroundStyle(Color.muted)
            HStack {
                TextField("When I say", text: $phrase).inputField()
                Image(systemName: "arrow.right")
                TextField("Write this", text: $replacement, axis: .vertical).lineLimit(1...3).inputField()
                Button(editing == nil ? "Add" : "Save") {
                    let rule = Phrase(spoken: phrase.trimmed, written: replacement)
                    model.phrases.removeAll { $0.id == editing || $0.spoken.lowercased() == rule.spoken.lowercased() }
                    model.phrases.append(rule)
                    editing = nil; phrase = ""; replacement = ""
                }.buttonStyle(Raised(dark: true)).disabled(phrase.trimmed.isEmpty || replacement.trimmed.isEmpty)
            }
            ForEach(model.phrases) { rule in
                Divider()
                HStack {
                    Text(rule.spoken).foregroundStyle(Color.muted)
                    Image(systemName: "arrow.right")
                    Text(rule.written)
                    Spacer()
                    Button { editing = rule.id; phrase = rule.spoken; replacement = rule.written } label: { Image(systemName: "pencil") }
                    Button { model.phrases.removeAll { $0.id == rule.id } } label: { Image(systemName: "trash") }
                }
            }
        }.padding(18).surface()
    }

    let examples = [
        ("globe", "Search for anything on the web"), ("music.note", "Play a song on Spotify"),
        ("headphones", "What song is currently playing on Spotify?"), ("forward.fill", "Skip the current song"),
        ("calendar", "What is on my calendar for today?"), ("clock", "What time is it?"),
        ("macwindow", "Open Safari"), ("globe", "Search for lunar eclipses"),
        ("map", "Map of San Francisco"), ("timer", "Set a timer for 5 minutes"),
        ("note.text", "Take a note, buy fresh bread"), ("envelope", "Draft an email Thanks for the update"),
        ("doc.on.clipboard", "Copy the meeting is at noon"), ("pause.fill", "Pause Spotify"),
        ("calendar", "What day is it?"), ("clock.arrow.circlepath", "Show history")
    ]
    @ViewBuilder var agent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Say it, and it gets done").font(.system(size: 30, weight: .bold)).foregroundStyle(.white)
            Text("Sotto shows what it understood and waits before anything sends or changes.").foregroundStyle(.white.opacity(0.68))
        }.padding(26).frame(maxWidth: .infinity, alignment: .leading).background(Color.black, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        HStack {
            Label("Active app context", systemImage: "cursorarrow.click.2").foregroundStyle(Color.muted)
            Spacer(); Text(NSWorkspace.shared.frontmostApplication?.localizedName ?? "Ready").fontWeight(.semibold)
        }.padding(16).surface()
        HStack {
            TextField("What would you like to do?", text: $model.query).inputField().onSubmit { model.run(model.query) }
            Button { model.begin(.agent) } label: { Image(systemName: input.mode == nil ? "mic.fill" : "stop.fill") }.buttonStyle(Raised())
            Button("Run") { model.run(model.query) }.buttonStyle(Raised(dark: true)).disabled(model.query.trimmed.isEmpty || model.processing)
        }
        if model.processing || !model.response.isEmpty {
            HStack(alignment: .top) {
                if model.processing { ProgressView().controlSize(.small); Text("Thinking…") }
                else { Text(model.response).textSelection(.enabled); Spacer(); copyButton(model.response) }
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).surface()
        }
        Text("Try a command").font(.system(size: 16, weight: .semibold))
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            ForEach(examples, id: \.1) { icon, example in
                Button { model.query = example } label: {
                    HStack {
                        Image(systemName: icon).frame(width: 22)
                        Text(example).font(.system(size: 13)).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "arrow.up.left").foregroundStyle(Color.muted)
                    }.padding(.horizontal, 13).frame(height: 54).surface(12).contentShape(Rectangle())
                }
            }
        }
        info("text.cursor", "With text selected in another app", "Say “Read this”, “Make this uppercase”, “Make this lowercase”, “Title case” or “Clean this up”. Requires Accessibility.")
        if model.reader.isSpeaking { Button("Stop reading") { model.reader.stopSpeaking(at: .immediate) }.buttonStyle(Raised()) }
        VStack(alignment: .leading, spacing: 10) {
            Text("Command packs").font(.system(size: 16, weight: .semibold))
            Text("Precise actions for common apps, plus generic Open, Search, Write, Copy, Map, Note, and text-edit commands.").foregroundStyle(Color.muted)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145))], spacing: 8) {
                ForEach([("globe", "Safari / Chrome"), ("music.note", "Spotify"), ("calendar", "Calendar"), ("note.text", "Notes / TextEdit"), ("folder", "Finder"), ("keyboard", "Any text field")], id: \.1) { icon, name in
                    Label(name, systemImage: icon).padding(10).frame(maxWidth: .infinity, alignment: .leading).surface(10)
                }
            }
        }
    }

    @ViewBuilder var settings: some View {
        VStack(spacing: 0) {
            line("Microphone & Speech Recognition", "Needed to transcribe speech. Recording starts only when you trigger it.") {
                if input.ready { Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                else { Button("Enable") { input.requestAccess() }.buttonStyle(Raised(dark: true)) }
            }
            Divider()
            line("Typing permissions", "In Privacy & Security, allow Sotto to control the apps you dictate into. On macOS 27.3 or later, use System & App Protection Override → Choose Apps. On older Macs, look for Accessibility or Device Control and Data Access.") {
                Button("Open Settings") { input.settings("Accessibility") }.buttonStyle(Raised())
            }
            Divider()
            toggle("Keyboard shortcuts", "Hold Fn to speak. Esc cancels. Agent Mode is available from the notch or dashboard.", $model.shortcuts)
        }.surface()
        Text("Privacy").font(.system(size: 16, weight: .semibold))
        VStack(spacing: 0) {
            toggle("On-device recognition only", "Turning this off allows Apple Speech to process audio online.", $model.local)
            Divider()
            toggle("Save history on this Mac", "Keep up to 500 recent entries, including commands and responses.", $model.saveHistory)
            if !model.history.isEmpty {
                Divider()
                line("Delete all history", "Includes flagged entries. Saved note files are kept.") {
                    Button("Delete…") { confirm = true }.buttonStyle(Raised())
                        .alert("Delete all voice history?", isPresented: $confirm) {
                            Button("Cancel", role: .cancel) {}
                            Button("Delete", role: .destructive) { model.history = []; model.latest = ""; model.response = ""; model.clearConversation() }
                        }
                }
            }
        }.surface()
        Text("Agent").font(.system(size: 16, weight: .semibold))
        VStack(spacing: 0) {
            toggle("Speak replies", "Off by default. Enable to read replies and selections aloud.", $model.spoken)
            if model.appleModel || model.useAI {
                Divider()
                line("Conversation", "Uses the last three AI turns until you quit. Say “this” to include selected text.") {
                    Button("Forget conversation") { model.clearConversation() }.buttonStyle(Raised())
                }
            }
            Divider()
            toggle("Apple on-device AI", "For questions beyond built-in commands. Requires Apple Intelligence and the Foundation Models CLI license. Review the terms in Terminal with fm license --show.", $model.appleModel)
                .onChange(of: model.appleModel) { _, enabled in
                    model.clearConversation()
                    if enabled { model.useAI = false }
                }
            Divider()
            toggle("Use Ollama for other requests", "Requires a running model on this Mac. Questions and relevant selected text go to the local Ollama server.", $model.useAI)
                .onChange(of: model.useAI) { _, enabled in
                    model.clearConversation()
                    if enabled { model.appleModel = false }
                }
            if model.useAI {
                Divider()
                line("Model name") { TextField("Model", text: $model.aiModel).inputField().frame(width: 210) }
            }
        }.surface()
        Text("Sotto 1.4  ·  Mac notch assistant").font(.caption).foregroundStyle(Color.muted)
    }
}
