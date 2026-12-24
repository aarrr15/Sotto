import SwiftUI
import AppKit

@main
final class Application: NSObject, NSApplicationDelegate {
    let model = Model()
    var window: NSWindow!
    var notch: NotchController!
    var status: NSStatusItem!
    var monitors: [Any] = []
    var pending: Mode?
    var fn = FnHold()
    var lastToken = UUID()

    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = Application()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let root = Dashboard(model: model, input: model.input)
        let host = NSHostingView(rootView: root)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1050, height: 668),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "Sotto"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.contentMinSize = NSSize(width: 890, height: 560)
        window.center()
        window.setFrameAutosaveName("SottoWindow")
        notch = NotchController(model)
        model.openWindow = { [weak self] in self?.open() }
        model.displayHUD = { [weak self] recording in
            guard let self else { return }
            if recording {
                self.notch.clearResult()
                self.notch.reveal(for: 2)
            } else { self.notch.message(self.model.notice) }
        }
        model.hideHUD = { [weak self] in
            if self?.model.input.mode == nil { self?.notch.ending() }
        }
        makeMenus()
        installShortcuts()
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        let wasTrusted = model.input.accessibility
        model.input.refresh()
        if !wasTrusted && model.input.accessibility {
            monitors.forEach(NSEvent.removeMonitor)
            monitors.removeAll()
            installShortcuts()
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { notch.reveal(for: 8); return true }
    func applicationWillTerminate(_ notification: Notification) {
        model.input.cancel()
        monitors.forEach(NSEvent.removeMonitor)
    }
    @objc func reveal() { notch.reveal(for: 10) }
    @objc func history() { model.navigate(.history) }
    @objc func open() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
    @objc func dictation() { notch.toggle(.dictate) }
    @objc func insertLast() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.model.insertLast() }
    }
    @objc func agent() { notch.toggle(.agent) }
    @objc func preferences() { model.navigate(.settings) }
    @objc func stopReading() { model.reader.stopSpeaking(at: .immediate) }
    @objc func cancel() { model.input.cancel() }

    func makeMenus() {
        let bar = NSMenu()
        let app = NSMenu()
        func item(_ title: String, _ selector: Selector, _ key: String = "") -> NSMenuItem {
            let i = NSMenuItem(title: title, action: selector, keyEquivalent: key)
            i.target = self
            return i
        }
        app.addItem(item("Show Sotto", #selector(open)))
        app.addItem(item("Settings…", #selector(preferences), ","))
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Sotto", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit Sotto", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = app
        let edit = NSMenu(title: "Edit")
        for (name, action, key) in [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                    ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: name, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        let win = NSMenu(title: "Window")
        win.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        win.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = win
        NSApp.mainMenu = bar
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Sotto")
        let menu = NSMenu()
        menu.addItem(item("Show notch", #selector(reveal)))
        menu.addItem(item("History", #selector(history)))
        menu.addItem(.separator())
        menu.addItem(item("Start or finish dictation", #selector(dictation)))
        menu.addItem(item("Insert Last Dictation", #selector(insertLast)))
        menu.addItem(item("Start or finish Agent", #selector(agent)))
        menu.addItem(item("Cancel recording", #selector(cancel)))
        menu.addItem(item("Stop reading", #selector(stopReading)))
        menu.addItem(.separator())
        menu.addItem(item("Settings…", #selector(preferences)))
        menu.addItem(withTitle: "Quit Sotto", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        status.menu = menu
    }
    func installShortcuts() {
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        if let token = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            _ = self?.handle(event)
        }) { monitors.append(token) }
        if let token = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.handle(event) == true ? nil : event
        }) { monitors.append(token) }
    }
    func handle(_ event: NSEvent) -> Bool {
        if event.type == .keyDown && event.keyCode == 53 && model.input.mode != nil {
            cancel()
            return true
        }
        if event.type == .flagsChanged && event.keyCode == 63 {
            pending = nil
            let flags = event.modifierFlags
            let ready = model.shortcuts && model.input.ready && model.input.mode == nil
                && flags.intersection([.command, .shift, .control, .option]).isEmpty
            switch fn.update(pressed: flags.contains(.function), time: event.timestamp,
                             canBegin: ready, holdingDictation: model.hold == .dictate) {
            case .start: model.begin(.dictate, held: true)
            case .finish: model.input.stop()
            case .cancel: model.input.cancel()
            case .ignore: break
            }
            return false
        }
        guard model.shortcuts && model.input.ready else { return false }
        if event.type == .flagsChanged && (event.keyCode == 54 || event.keyCode == 55) && event.modifierFlags.contains(.command) && model.input.mode != nil {
            return false
        }
        if event.type == .keyDown {
            pending = nil
            if model.hold != nil && !model.input.finishing { model.input.cancel() }
            return false
        }
        guard [54,55,61].contains(event.keyCode) else { pending = nil; return false }
        let flag: NSEvent.ModifierFlags = event.keyCode == 61 ? .option : .command
        if event.modifierFlags.contains(flag) {
            guard model.input.mode == nil, event.modifierFlags.intersection([.command,.shift,.control,.option,.function]).subtracting(flag).isEmpty else { pending = nil; return false }
            pending = .agent
            let token = UUID()
            lastToken = token
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self, self.pending == .agent, self.lastToken == token, self.model.input.mode == nil else { return }
                self.pending = nil
                self.model.begin(.agent, held: true)
            }
        } else {
            pending = nil
            if model.hold == .agent { model.input.stop() }
        }
        return false
    }
}
