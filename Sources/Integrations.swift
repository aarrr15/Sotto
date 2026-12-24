import AppKit
import EventKit

enum Agenda {
    static func today(_ done: @escaping (String) -> Void) {
        let store = EKEventStore()
        store.requestFullAccessToEvents { granted, _ in
            guard granted else {
                DispatchQueue.main.async { done("Allow Calendar access in System Settings to see today’s events.") }
                return
            }
            let cal = Calendar.current
            let start = cal.startOfDay(for: Date())
            let end = cal.date(byAdding: .day, value: 1, to: start)!
            let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
            let events = store.events(matching: predicate).filter { $0.status != .canceled }.sorted { $0.startDate < $1.startDate }
            let lines = events.map { item -> String in
                let time = item.isAllDay ? "All day" : item.startDate.formatted(date: .omitted, time: .shortened)
                return "\(time) — \(item.title ?? "Event")"
            }
            DispatchQueue.main.async {
                done(lines.isEmpty ? "Nothing on your calendar today." : lines.joined(separator: "\n"))
            }
        }
    }
}

enum Spotify {
    // Use fixed Apple event commands only. A transcript never becomes executable code.
    static func perform(_ action: MusicAction, done: @escaping (String) -> Void) {
        guard NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == "com.spotify.client" }) else {
            done("Open Spotify and start a track first.")
            return
        }
        let operation: String
        switch action {
        case .search(let query):
            let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
            let url = URL(string: "spotify:search:\(encoded)") ?? URL(string: "https://open.spotify.com/search/\(encoded)")!
            DispatchQueue.main.async { done(NSWorkspace.shared.open(url) ? "Searching Spotify for \"\(query)\"." : "Couldn’t open Spotify search.") }
            return
        case .current: operation = ""
        case .pause: operation = "pause"
        case .play: operation = "play"
        case .previous: operation = "previous track"
        case .next: operation = "next track"
        }
        let source = """
        tell application id "com.spotify.client"
            \(operation)
            if "\(operation)" is "pause" then return "Paused Spotify."
            if "\(operation)" is not "" then delay 0.3
            set songName to name of current track
            set singer to artist of current track
            if "\(operation)" is "next track" then return "Skipped to the next Spotify track. " & songName & " by " & singer & "."
            if player state is playing then return "Spotify is playing " & songName & " by " & singer & "."
            return "Spotify is paused on " & songName & " by " & singer & "."
        end tell
        """
        DispatchQueue.global(qos: .userInitiated).async {
            var error: NSDictionary?
            let reply = NSAppleScript(source: source)?.executeAndReturnError(&error).stringValue
            let denied = error?[NSAppleScript.errorNumber] as? Int == -1743
            let failure = denied ? "Allow Sotto to control Spotify in Privacy & Security → Automation." : "Couldn’t read the track. Check that Spotify is playing."
            DispatchQueue.main.async { done(reply ?? failure) }
        }
    }
}
