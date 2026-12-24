import SwiftUI
import AVFoundation

enum Page: String, CaseIterable {
    case home = "Dashboard", dictation = "Dictation", agent = "Agent", history = "History", settings = "Settings"
    var icon: String {
        switch self {
        case .home: return "square.grid.2x2"
        case .dictation: return "mic"
        case .agent: return "sparkles"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        }
    }
}

final class Model: ObservableObject {
    let input = VoiceInput()
    @Published var page = Page.home
    @Published var latest = ""
    @Published var response = ""
    @Published var query = ""
    @Published var processing = false
    @Published var timerEnd: Date?
    @Published var history: [Entry] = [] { didSet { save(history, "history") } }
    @Published var phrases: [Phrase] = [] { didSet { save(phrases, "phrases") } }
    @Published var notice = ""
    @Published var activeApp: NSRunningApplication?
    @Published var hold: Mode?
    @AppStorage("local") var local = true
    @AppStorage("language") var language = "en-US"
    @AppStorage("cleanup") var cleanup = true
    @AppStorage("punctuation") var punctuation = true
    @AppStorage("saveHistory") var saveHistory = true
    @AppStorage("automatic") var automatic = true
    @AppStorage("voiceRepliesOptIn") var spoken = false
    @Published var testActive = false
    @Published var testResult = ""
    @Published var requestText = ""
    var noticeQuote = ""
    @AppStorage("shortcuts") var shortcuts = true
    @AppStorage("appleModel") var appleModel = false
    private var conversation: [String] = []
    @AppStorage("useAI") var useAI = false
    @AppStorage("model") var aiModel = "llama3.2"
    let reader = AVSpeechSynthesizer()
    private var timer: Timer?
    private var toast = UUID()
    private var insertion = UUID()
    var noticeOpensPermissions = false
    var startedAt = ProcessInfo.processInfo.systemUptime
    var openWindow: () -> Void = {}
    var displayHUD: (Bool) -> Void = { _ in }
    var hideHUD: () -> Void = {}
    private let storage = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Sotto", isDirectory: true)

    init() {
        history = load("history") ?? []
        phrases = load("phrases") ?? []
        input.onFinish = { [weak self] mode, text in self?.process(mode, text) }
        input.onError = { [weak self] error in if let self {
            if self.testActive { self.testResult = error; self.testActive = false }
            self.show(error, seconds: 6)
        } }
        input.onEnd = { [weak self] in self?.hold = nil; self?.hideHUD() }
    }
    private func load<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: storage.appendingPathComponent(name + ".json")) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
    private func save<T: Encodable>(_ value: T, _ name: String) {
        do {
            try FileManager.default.createDirectory(at: storage, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try JSONEncoder().encode(value).write(to: storage.appendingPathComponent(name + ".json"), options: .atomic)
        } catch { show("Couldn’t save \(name) on this Mac.") }
    }
    func show(_ text: String, seconds: Double = 3, permission: Bool = false, quote: String = "") {
        noticeQuote = quote
        noticeOpensPermissions = permission
        notice = text
        let key = UUID()
        toast = key
        if input.mode == nil { displayHUD(false) }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.toast == key else { return }
            self.notice = ""
            if self.input.mode == nil { self.hideHUD() }
        }
    }
    func navigate(_ target: Page) { page = target; openWindow() }
    func testMic() {
        if testActive && input.mode != nil { input.stop(); return }
        guard input.mode == nil else { return }
        if !input.ready { input.requestAccess(); return }
        testResult = ""
        begin(.dictate, test: true)
    }

    func begin(_ mode: Mode, held: Bool = false, test: Bool = false) {
        guard input.mode == nil else { if !held { input.stop() }; return }
        input.refresh()
        guard input.ready else {
            navigate(.settings)
            if !held { input.requestAccess() }
            return
        }
        testActive = test
        requestText = ""
        insertion = UUID()
        noticeOpensPermissions = false
        reader.stopSpeaking(at: .immediate)
        activeApp = NSWorkspace.shared.frontmostApplication
        hold = held ? mode : nil
        toast = UUID()
        notice = ""
        input.autoFinish = test || (mode == .agent && !held)
        input.start(mode, language: mode == .dictate ? language : "en-US", offline: local,
                    punctuation: punctuation, vocabulary: mode == .dictate ? phrases.map(\.spoken) : ["Safari", "TextEdit", "Sotto", "Hey Sotto", "Spotify", "GitHub.com", "calendar"])
        if input.mode != nil { displayHUD(true) } else { hold = nil }
    }
    func record(_ mode: Mode, _ request: String, _ output: String, app: NSRunningApplication?) {
        guard saveHistory else { return }
        let item = Entry(mode: mode, app: app?.localizedName ?? "Sotto", bundle: app?.bundleIdentifier, text: request, result: output)
        var next = [item] + history
        if next.count > 500, let index = next.lastIndex(where: { !$0.pinned }) { next.remove(at: index) }
        history = next
    }
    func process(_ mode: Mode, _ text: String) {
        requestText = text
        if testActive {
            testActive = false
            testResult = text
            show("Microphone test passed", quote: text)
            return
        }
        if mode == .agent { run(text, app: activeApp); return }
        let edited = text.formattedSpeech(clean: cleanup && language.hasPrefix("en"), phrases: phrases)
        guard !edited.isEmpty else { show("No words to insert."); return }
        requestText = edited
        latest = edited
        record(mode, edited, "", app: activeApp)
        if automatic { insertDictation(edited, into: activeApp) }
        else {
            Editor.copy(edited)
            show("Copied to clipboard.", quote: edited)
        }
    }

    func insertLast() {
        guard !latest.isEmpty else { show("No dictation yet this session."); return }
        guard input.mode == nil else { return }
        insertDictation(latest, into: NSWorkspace.shared.frontmostApplication)
    }

    private func insertDictation(_ text: String, into app: NSRunningApplication?) {
        let key = UUID()
        insertion = key
        func attempt(_ retries: Int) {
            guard insertion == key, input.mode == nil else { return }
            let outcome: InsertionAttempt
            do { try Editor.insert(text, into: app); outcome = .sent }
            catch Editor.Issue.noField { outcome = .missingField }
            catch Editor.Issue.permission { outcome = .accessDenied }
            catch Editor.Issue.secure { outcome = .protectedField }
            catch Editor.Issue.changedApp { outcome = .switchedApp }
            catch { outcome = .failed }
            if outcome.retryable && retries > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { attempt(retries - 1) }
                return
            }
            if let message = outcome.message(for: app?.localizedName ?? "this app") {
                show(message, seconds: 6, permission: outcome == .accessDenied, quote: outcome == .protectedField ? "" : text)
            } else {
                show("Sent to " + (app?.localizedName ?? "the active app"), quote: text)
            }
        }
        attempt(2)
    }
    func speak(_ message: String) {
        guard spoken else { return }
        reader.stopSpeaking(at: .immediate)
        reader.speak(AVSpeechUtterance(string: message))
    }
    func openApp(_ name: String) -> String {
        let manager = NSWorkspace.shared
        let key = name.lowercased()
        let aliases = ["chrome":"Google Chrome", "settings":"System Settings", "vs code":"Visual Studio Code",
                       "text edit":"TextEdit", "calculator":"Calculator", "apple music":"Music", "apple maps":"Maps"]
        let title = aliases[key] ?? name
        let directories = ["/Applications", "/System/Applications", "/System/Applications/Utilities", "/Applications/Utilities",
                           NSHomeDirectory() + "/Applications", "/System/Library/CoreServices"]
        let running = manager.runningApplications.first { $0.localizedName?.lowercased() == title.lowercased() }?.bundleURL
        let installed = directories.lazy.compactMap { dir in
            (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: dir), includingPropertiesForKeys: nil))?
                .first { $0.pathExtension == "app" && $0.deletingPathExtension().lastPathComponent.lowercased() == title.lowercased() }
        }.first
        guard let url = running ?? installed, url.pathExtension == "app", manager.open(url) else {
            return "Couldn’t find “\(title)” in Applications."
        }
        return "Opened \(url.deletingPathExtension().lastPathComponent)."
    }
    func run(_ raw: String, app: NSRunningApplication? = nil) {
        let text = raw.trimmed
        guard !text.isEmpty, !processing else { return }
        query = ""
        if app == nil || input.finishTime == nil { startedAt = ProcessInfo.processInfo.systemUptime }
        else if let end = input.finishTime { startedAt = end }
        requestText = text
        let action = Command.parse(text)
        var answer: String
        func open(_ url: URL?, _ success: String) -> String {
            guard let url, NSWorkspace.shared.open(url) else { return "Couldn’t open that request." }
            return success
        }
        switch action {
        case .write(let body):
            guard !body.trimmed.isEmpty else { answer = "I didn’t hear anything to write."; break }
            guard let target = app else { answer = "Click a text field first, then ask Sotto to write."; break }
            do { try Editor.insert(body.formattedSpeech(clean: true, phrases: phrases), into: target); answer = "Wrote the text into \(target.localizedName ?? "the active app")." }
            catch { answer = "Couldn’t write into \(target.localizedName ?? "the active app"). Check the text field." }
        case .site(let host):
            answer = open(URL(string: "https://" + host), "Opened \(host).")
        case .spotify(let action):
            processing = true
            Spotify.perform(action) { [weak self] reply in
                self?.processing = false
                self?.finish(text, reply, app)
            }
            return
        case .agenda:
            processing = true
            Agenda.today { [weak self] reply in
                self?.processing = false
                self?.finish(text, reply, app, privateResult: true)
            }
            return
        case .open(let name):
            answer = openApp(name)
            if text.localizedCaseInsensitiveContains("switch to") && answer.hasPrefix("Opened ") {
                answer = "Switched to " + answer.dropFirst(7)
            }
        case .search(let term): answer = open(webURL("https://www.google.com/search", term), "Searching for “\(term)”.")
        case .video(let term):
            let browser = app?.localizedName ?? ""
            let target = (browser.localizedCaseInsensitiveContains("Safari") || browser.localizedCaseInsensitiveContains("Chrome")) ? "YouTube" : "the web"
            answer = open(webURL("https://www.youtube.com/results", term), "Searching YouTube for “\(term)” in \(target).")
        case .map(let place): answer = open(webURL("https://maps.apple.com/", place), "Showing “\(place)” in Maps.")
        case .note(let body):
            do {
                let folder = storage.appendingPathComponent("Notes", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                let url = folder.appendingPathComponent("Note \(UUID().uuidString.prefix(8)).txt")
                try body.write(to: url, atomically: true, encoding: .utf8)
                answer = open(url, "Note saved and opened.")
            } catch { answer = "Couldn’t save that note." }
        case .draft(let body): answer = open(webURL("mailto:", body, parameter: "body"), "Opened a draft in your mail app.")
        case .copy(let body): Editor.copy(body); answer = "Copied to clipboard."
        case .timer(let seconds):
            timer?.invalidate()
            timerEnd = Date().addingTimeInterval(TimeInterval(seconds))
            timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(seconds), repeats: false) { [weak self] _ in
                self?.timerEnd = nil
                NSSound(named: "Glass")?.play()
                self?.show("Time’s up!", seconds: 10)
            }
            answer = "Timer set for " + (timerEnd ?? Date()).formatted(date: .omitted, time: .standard)
        case .cancelTimer:
            answer = timerEnd == nil ? "No timer is running." : "Timer canceled."
            timer?.invalidate()
            timerEnd = nil
        case .time: answer = Date().formatted(date: .omitted, time: .shortened)
        case .date: answer = Date().formatted(date: .complete, time: .omitted)
        case .history: navigate(.history); answer = "Opened History."
        case .help: navigate(.agent); answer = "Try one of the commands below."
        case .read where !spoken: answer = "Spoken replies are off."
        case .read, .transform:
            guard let selected = Editor.selection(app), !selected.isEmpty else {
                finish(text, "Select text in another app, then hold Command to give this command.", app)
                return
            }
            if case .transform(let op) = action {
                let value: String
                switch op {
                case "uppercase": value = selected.uppercased()
                case "lowercase": value = selected.lowercased()
                case "title case": value = selected.capitalized
                default: value = selected.formattedSpeech(clean: true, phrases: phrases)
                }
                guard !value.isEmpty else { finish(text, "No text to replace.", app); return }
                do { try Editor.insert(value, into: app); answer = "Updated selection." }
                catch { answer = "Couldn’t update the selection in this app." }
            } else { speak(selected); answer = "Reading selection." }
        case .ask, .unknown:
            let normalized = text.lowercased().sub("[.?!]+$", "").trimmed
            if ["hi","hello","hey","hi there","hello there","hey there","hey sotto","hello sotto","are you there"].contains(normalized) {
                answer = "Hi! I’m here. What can I do for you?"
                break
            }
            if useAI || appleModel {
                let selection = text.lowercased().contains("this") ? Editor.selection(app) : nil
                ask(text, selection: selection, app: app)
                return
            }
            answer = "I’m not sure what you want me to do with “\(text)”. Should I open something, search the web, write it, or answer a question?"
        }
        finish(text, answer, app)
    }
    func finish(_ text: String, _ answer: String, _ app: NSRunningApplication?, privateResult: Bool = false) {
        response = answer
        record(.agent, text, privateResult ? "Checked today’s calendar." : answer, app: app)
        if app == nil && Command.parse(text) != .history { page = .agent }
        show(answer, seconds: 7, quote: text)
        if spoken && answer != "Reading selection." { speak(answer) }
    }
    private func ask(_ text: String, selection: String?, app: NSRunningApplication?) {
        processing = true
        if app != nil { show("Thinking…", quote: text) }
        let instructions = "You are a voice assistant. Reply in one or two short sentences. You cannot perform computer actions. Don't use Markdown."
        let context = conversation.suffix(3).joined(separator: "\n")
        let prompt = context + "\nUser: " + text + (selection.map { "\nSelected text:\n" + $0.prefix(2500) } ?? "")
        let complete: (String?, String) -> Void = { value, fallback in
            DispatchQueue.main.async {
                self.processing = false
                if let value, !value.trimmed.isEmpty {
                    self.conversation = Array((self.conversation + ["User: \(text)\nAssistant: \(value.prefix(600))"]).suffix(3))
                    self.finish(text, value.trimmed, app)
                } else { self.finish(text, fallback, app) }
            }
        }
        if appleModel {
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/fm")
                process.arguments = ["respond", "--model", "system", "--no-stream", "--instructions", instructions, "--text", prompt]
                let output = Pipe()
                process.standardOutput = output
                process.standardError = FileHandle.nullDevice
                process.standardInput = FileHandle.nullDevice
                let failure = "Apple’s local model is unavailable. Check Apple Intelligence and the Foundation Models CLI license."
                do {
                    try process.run()
                    DispatchQueue.global().asyncAfter(deadline: .now() + 45) {
                        if process.isRunning { process.terminate() }
                    }
                    let data = output.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    complete(process.terminationStatus == 0 ? String(data: data, encoding: .utf8) : nil, failure)
                } catch { complete(nil, failure) }
            }
            return
        }
        var request = URLRequest(url: URL(string: "http://127.0.0.1:11434/api/generate")!, timeoutInterval: 90)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "model": aiModel, "prompt": prompt, "stream": false,
            "system": instructions
        ])
        URLSession.shared.dataTask(with: request) { data, _, _ in
            let body = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String:Any] }
            complete(body?["response"] as? String, "Couldn’t reach the selected Ollama model. Check the model name and local server in Settings.")
        }.resume()
    }
    func clearConversation() { conversation = [] }
}
