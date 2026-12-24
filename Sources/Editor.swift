import AppKit

enum Editor {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    enum Issue: Error {
        case changedApp, permission, secure, noField, unavailable
    }

    // Ask the target app directly. A global trust check alone cannot tell
    // whether the user has authorized this particular app in Choose Apps.
    private static func focus(_ app: NSRunningApplication) throws -> AXUIElement {
        guard app.isActive, !app.isTerminated else { throw Issue.changedApp }
        let owner = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(owner, 0.35)
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(owner, kAXFocusedUIElementAttribute as CFString, &value)
        guard error == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            if error == .apiDisabled { throw Issue.permission }
            // A missing focus attribute can also mean a non-native editor.
            // Distinguish that from an app which refuses all AX queries.
            var role: CFTypeRef?
            let status = AXUIElementCopyAttributeValue(owner, kAXRoleAttribute as CFString, &role)
            if status == .apiDisabled || (status != .success && !AXIsProcessTrusted()) { throw Issue.permission }
            throw Issue.noField
        }
        let field = value as! AXUIElement
        var subrole: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(field, kAXSubroleAttribute as CFString, &subrole)
        if status == .apiDisabled { throw Issue.permission }
        if subrole as? String == kAXSecureTextFieldSubrole { throw Issue.secure }
        if status == .invalidUIElement || status == .cannotComplete { throw Issue.noField }
        return field
    }

    static func selection(_ app: NSRunningApplication?) -> String? {
        guard let app, app != .current, let field = try? focus(app) else { return nil }
        var ref: CFTypeRef?
        AXUIElementCopyAttributeValue(field, kAXSelectedTextAttribute as CFString, &ref)
        return ref as? String
    }

    static func insert(_ text: String, into app: NSRunningApplication?) throws {
        guard let app, app.isActive, !app.isTerminated else { throw Issue.changedApp }
        if app == .current {
            guard let view = NSApp.keyWindow?.firstResponder as? NSTextView, view.isEditable else { throw Issue.noField }
            if view.delegate is NSSecureTextField { throw Issue.secure }
            view.insertText(text, replacementRange: view.selectedRange())
            return
        }
        let field = try focus(app)
        guard app.isActive else { throw Issue.changedApp }
        // Replacing AXSelectedText inserts at a zero-length selection too.
        let result = AXUIElementSetAttributeValue(field, kAXSelectedTextAttribute as CFString, text as CFString)
        switch result {
        case .success: return
        case .apiDisabled: throw Issue.permission
        case .invalidUIElement: throw Issue.noField
        case .cannotComplete: throw Issue.unavailable // Avoid duplicating a timed-out write.
        default: break
        }
        // Web and Electron editors often expose their cursor but reject AX writes.
        // Paste only in the same authorized, still-focused field.
        let current = try focus(app)
        guard CFEqual(current, field), app.isActive else { throw Issue.changedApp }
        try paste(text, into: app)
    }

    private static func paste(_ text: String, into app: NSRunningApplication) throws {
        guard let source = CGEventSource(stateID: .privateState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false) else { throw Issue.unavailable }
        let board = NSPasteboard.general
        let original = board.changeCount
        let snapshot = (board.pasteboardItems ?? []).map { item -> NSPasteboardItem in
            let saved = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { saved.setData(data, forType: type) }
            }
            return saved
        }
        guard app.isActive, original == board.changeCount else { throw Issue.changedApp }
        board.clearContents()
        guard board.setString(text, forType: .string) else {
            if !snapshot.isEmpty { board.writeObjects(snapshot) }
            throw Issue.unavailable
        }
        let stamp = board.changeCount
        for event in [down, up] {
            event.flags = .maskCommand
            event.postToPid(app.processIdentifier)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            if board.changeCount == stamp {
                board.clearContents()
                if !snapshot.isEmpty { board.writeObjects(snapshot) }
            }
        }
    }
}
