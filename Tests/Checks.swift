import Foundation
@main enum Checks {
    static func main() {
        let cases: [(String, Command)] = [
            ("Open github.com.", .site("github.com")), ("Open GitHub dot com", .site("github.com")),
            ("Open YouTube", .site("youtube.com")), ("Open YouTube on Google", .site("youtube.com")),
            ("Go on YouTube on Safari", .site("youtube.com")),
            ("Open Google", .site("google.com")), ("Open Gmail", .site("gmail.com")),
            ("Open file:///tmp/test", .open("file:///tmp/test")), ("Open a.com@b.com", .open("a.com@b.com")),
            ("Switch to Spotify", .open("Spotify")), ("What song is currently playing on Spotify?", .spotify(.current)),
            ("Skip the current song.", .spotify(.next)), ("Skip the current track on Spotify", .spotify(.next)),
            ("What is on my calendar for today?", .agenda), ("What's on my calendar today?", .agenda),
            ("Hey Sotto, open Safari.", .open("Safari")),
            ("Sotto, what time is it?", .time), ("Sotto set a timer for five minutes", .timer(300)),
            ("Can you search the web for sea otters?", .search("sea otters")),
            ("Set a five-minute timer", .timer(300)),
            ("Set a timer for 2 hours.", .timer(7200)), ("9999999999999999999 hours", .unknown),
            ("timer for 0 seconds", .unknown), ("stop timer", .cancelTimer),
            ("Note: pick up milk", .note("pick up milk")), ("Take a note, buy tea", .note("buy tea")),
            ("draft an email Hello there", .draft("Hello there")),
            ("read this aloud", .read), ("make this uppercase", .transform("uppercase")),
            ("Open history", .history), ("run a shell command", .unknown),
            ("Hi there", .ask("Hi there")), ("Hello!", .ask("Hello")),
            ("Go to Spotify and play me a cool song", .spotify(.search("a cool song"))),
            ("Play me a funny video", .video("a funny video")),
            ("send a message", .unknown), ("please open", .unknown), ("", .unknown)
        ]
        for (input, expected) in cases {
            precondition(Command.parse(input) == expected, "\(input) -> \(Command.parse(input))")
        }
        let rules = [Phrase(spoken: "sow toe", written: "Sotto"), Phrase(spoken: "price", written: "$10")]
        precondition("um, the sow toe price".formattedSpeech(clean: true, phrases: rules) == "The Sotto $10")
        precondition("umbrella uh".formattedSpeech(clean: false, phrases: []) == "umbrella uh")
        precondition("prices".formattedSpeech(clean: true, phrases: rules) == "Prices")
        precondition(webURL("https://example.org", "a+b & c")?.absoluteString == "https://example.org?q=a%2Bb%20%26%20c")
        precondition(InsertionAttempt.sent.message(for: "Notes") == nil)
        precondition(InsertionAttempt.missingField.retryable)
        let terminal: [InsertionAttempt] = [.sent, .protectedField, .switchedApp, .failed, .accessDenied]
        precondition(terminal.allSatisfy { !$0.retryable })
        precondition(InsertionAttempt.accessDenied.message(for: "Safari")?.contains("Safari") == true)
        var fn = FnHold()
        for n in 0..<2 {
            let t = Double(n) * 0.1
            precondition(fn.update(pressed: true, time: t, canBegin: true, holdingDictation: false) == .start)
            precondition(fn.update(pressed: false, time: t+0.05, canBegin: false, holdingDictation: true) == .cancel)
        }
        precondition(fn.update(pressed: true, time: 1, canBegin: true, holdingDictation: false) == .start)
        precondition(fn.update(pressed: true, time: 1.2, canBegin: false, holdingDictation: true) == .ignore)
        precondition(fn.update(pressed: false, time: 2, canBegin: false, holdingDictation: true) == .finish)
        var speech = SpeechText()
        speech.receive("quiet words", final: false)
        speech.receive("", final: true)
        precondition(speech.value == "quiet words" && !speech.confirmed)
        speech.receive("Quiet words.", final: true)
        precondition(speech.confirmed && speech.value == "Quiet words.")
        precondition(NotchLayout.height(quote: "Open Notes", reply: "Opened Notes.") >= 150)
        precondition(NotchLayout.height(quote: String(repeating:"x", count:2000), reply:"Sent") == 296)
        precondition("hello new line world".formattedSpeech(clean: true, phrases: []) == "Hello\nworld")
        print("\(cases.count + 20) checks passed")
    }
}
