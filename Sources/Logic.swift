import Foundation

enum Mode: String, Codable, CaseIterable {
    case dictate = "Dictation", agent = "Agent"
    var symbol: String { self == .dictate ? "mic.fill" : "sparkles" }
    var shortcut: String { self == .dictate ? "fn" : "⌘" }
}

struct Entry: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    let mode: Mode
    let app: String
    let bundle: String?
    let text: String
    let result: String
    var pinned = false
}

struct Phrase: Codable, Identifiable {
    var id = UUID()
    var spoken: String
    var written: String
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    func sub(_ pattern: String, _ replacement: String) -> String {
        replacingOccurrences(of: pattern, with: replacement, options: [.regularExpression, .caseInsensitive])
    }
    func formattedSpeech(clean: Bool, phrases: [Phrase]) -> String {
        var value = trimmed
        if clean {
            value = value.sub(#"[ ,]*\bnew paragraph\b[ ,]*"#, "\n\n")
                .sub(#"[ ,]*\bnew line\b[ ,]*"#, "\n")
                .sub(#"\b(?:u+m+|u+h+|erm+)\b[, ]*"#, "")
                .sub(#"[ \t]+"#, " ").sub(#" +([,.;!?])"#, "$1").trimmed
            if let c = value.first, c.isLowercase { value = c.uppercased() + value.dropFirst() }
        }
        for rule in phrases.sorted(by: { $0.spoken.count > $1.spoken.count }) where !rule.spoken.trimmed.isEmpty {
            let escaped = NSRegularExpression.escapedPattern(for: rule.spoken.trimmed)
            value = value.sub("(?<![\\p{L}\\p{N}])" + escaped + "(?![\\p{L}\\p{N}])",
                              NSRegularExpression.escapedTemplate(for: rule.written))
        }
        return value
    }
}

enum MusicAction: Equatable { case current, next, previous, pause, play, search(String) }

enum Command: Equatable {
    case spotify(MusicAction), agenda, site(String)
    case open(String), search(String), video(String), map(String), note(String), draft(String), copy(String), write(String)
    case timer(Int), cancelTimer, time, date, history, read, transform(String), ask(String), help, unknown

    static func parse(_ source: String) -> Command {
        let input = source.trimmed.sub(#"[.?!]+$"#, "").sub(#"^(?:(?:hey )?sotto,? |please |can you |could you )+"#, "").trimmed
        let key = input.lowercased()
        if ["hi", "hello", "hey", "hi there", "hello there", "hey there", "hey sotto", "hello sotto", "are you there"].contains(key) { return .ask(input) }
        if key.range(of: #"^(?:go to|open|switch to) spotify and play "#, options: .regularExpression) != nil {
            let tail = input.components(separatedBy: " and play ").last?.sub(#"^me\s+"#, "") ?? input
            return .spotify(.search(tail))
        }
        if key.range(of: #"^play (?:me )?.+ video$"#, options: .regularExpression) != nil {
            return .video(input.sub(#"^play (?:me )?"#, ""))
        }
        switch key {
        case "what song is currently playing on spotify", "what's playing", "what is playing", "what song is playing", "what song is currently playing", "what is playing on spotify", "what's playing on spotify", "what song is this", "what song is playing on spotify", "what's currently playing on spotify": return .spotify(.current)
        case "next track", "skip", "skip song", "skip the current song", "skip the current track", "skip the current song on spotify", "skip the current track on spotify", "skip this song", "skip this track", "next song", "next song on spotify", "skip to the next song", "skip the song": return .spotify(.next)
        case "previous track", "previous song", "previous song on spotify": return .spotify(.previous)
        case "pause spotify", "pause music", "pause the music": return .spotify(.pause)
        case "play spotify", "resume spotify", "resume music", "play music": return .spotify(.play)
        case "what is on my calendar for today", "what's on my calendar for today", "what's on my calendar today", "what is on my calendar today", "what's on my calendar", "what's my schedule today", "what is my schedule today", "show today's calendar", "show my calendar for today", "what meetings do i have today": return .agenda
        case "time", "what time is it", "what's the time": return .time
        case "date", "what's the date", "what day is it", "what is today's date": return .date
        case "history", "show history", "show my history", "open history": return .history
        case "help", "show commands", "what can you do": return .help
        case "cancel timer", "stop timer", "cancel the timer": return .cancelTimer
        case "read selection", "read this", "read this aloud", "read that": return .read
        case "uppercase", "uppercase this", "make this uppercase", "all caps": return .transform("uppercase")
        case "lowercase", "lowercase this", "make this lowercase": return .transform("lowercase")
        case "title case", "capitalize this": return .transform("title case")
        case "clean this up", "remove filler words": return .transform("clean up")
        default: break
        }
        let timer = #"^(?:(?:start|set) (?:a )?)?(?:timer (?:for )?)?(\d+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty|thirty)[ -](seconds?|minutes?|hours?)(?: timer)?$"#
        if let regex = try? NSRegularExpression(pattern: timer),
           let match = regex.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)) {
            let n = (key as NSString).substring(with: match.range(at: 1))
            let unit = (key as NSString).substring(with: match.range(at: 2))
            let numbers = ["a":1,"an":1,"one":1,"two":2,"three":3,"four":4,"five":5,"six":6,"seven":7,"eight":8,"nine":9,"ten":10,"fifteen":15,"twenty":20,"thirty":30]
            if let count = Int(n) ?? numbers[n], (1...86400).contains(count) {
                let seconds = count * (unit.hasPrefix("hour") ? 3600 : unit.hasPrefix("min") ? 60 : 1)
                if seconds <= 86400 { return .timer(seconds) }
            }
            return .unknown
        }
        let actions: [([String], (String) -> Command)] = [
            (["write", "type", "enter"], Command.write),
            (["play", "play on spotify"], { tail in .spotify(.search(tail)) }),
            (["search the web for", "search google for", "search for", "google", "look up", "search"], Command.search),
            (["directions to", "show me a map of", "map of", "map"], Command.map),
            (["take a note", "make a note", "new note", "note"], Command.note),
            (["draft an email", "draft email", "compose an email"], Command.draft),
            (["copy to clipboard", "copy"], Command.copy),
            (["open", "launch", "switch to", "go to", "go on"], Command.open),
            (["ask", "explain", "summarize", "rewrite", "translate"], { _ in .ask(input) })
        ]
        for (prefixes, make) in actions {
            for prefix in prefixes where key.hasPrefix(prefix + " ") || key.hasPrefix(prefix + ":") || key.hasPrefix(prefix + ",") {
                let tail = String(input.dropFirst(prefix.count)).sub(#"^[,: ]+"#, "")
                if !tail.isEmpty {
                    if ["open", "go to", "go on", "switch to", "launch"].contains(prefix) {
                        var host = tail.lowercased().sub(#"^https?://"#, "").sub(#"\s+dot\s+|\s*\.\s*"#, ".").sub(#"\s+(?:on|using)\s+(?:google|chrome|safari|the browser)$"#, "").sub(#"/$"#, "")
                        let aliases = ["youtube": "youtube.com", "google": "google.com", "gmail": "gmail.com", "google docs": "docs.google.com"]
                        if let alias = aliases[host] { host = alias }
                        if host.range(of: #"^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,24}$"#, options: .regularExpression) != nil {
                            return .site(host)
                        }
                    }
                    return make(tail)
                }
            }
        }
        return .unknown
    }
}

func webURL(_ base: String, _ query: String, parameter: String = "q") -> URL? {
    var components = URLComponents(string: base)
    components?.queryItems = [URLQueryItem(name: parameter, value: query)]
    let encoded = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    components?.percentEncodedQuery = encoded
    return components?.url
}

// Retry only before an insertion has taken place. Never follow the cursor
// to a different application, or post the same text after a successful write.
enum InsertionAttempt {
    case sent, missingField, accessDenied, protectedField, switchedApp, failed

    var retryable: Bool { self == .missingField }
    func message(for name: String) -> String? {
        switch self {
        case .sent: return nil
        case .missingField: return "Click a text field in \(name), then choose Insert Last Dictation in Sotto."
        case .accessDenied: return "Allow Sotto to type in \(name). Click here to open System Settings."
        case .protectedField: return "Sotto won’t type into a password field."
        case .switchedApp: return "Focus changed. Choose Insert Last Dictation in the app you want."
        case .failed: return "Couldn’t confirm insertion in \(name). Check the text field."
        }
    }
}

struct SpeechText {
    private(set) var value = ""
    private(set) var confirmed = false
    mutating func receive(_ text: String, final: Bool) {
        guard !text.trimmed.isEmpty, !confirmed else { return }
        value = text.trimmed
        confirmed = final
    }
}

struct FnHold {
    enum Action { case start, finish, cancel, ignore }
    private var since: TimeInterval?
    mutating func update(pressed: Bool, time: TimeInterval, canBegin: Bool, holdingDictation: Bool) -> Action {
        if pressed {
            guard since == nil, canBegin else { return .ignore }
            since = time
            return .start
        }
        defer { since = nil }
        guard let since, holdingDictation else { return .ignore }
        return time - since < 0.14 ? .cancel : .finish
    }
}

enum NotchLayout {
    static func height(quote: String, reply: String) -> CGFloat {
        func lines(_ text: String) -> Int {
            guard !text.isEmpty else { return 0 }
            return text.components(separatedBy: "\n").reduce(0) { $0 + max(1, ($1.count + 44) / 45) }
        }
        let count = lines(quote) + max(1, lines(reply))
        return min(296, CGFloat(90 + 25 * count + (reply.isEmpty || quote.isEmpty ? 0 : 14)))
    }
}
