import SwiftUI
import AppKit

struct Cutout {
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat
    // The reference rests entirely inside the menu bar. The camera
    // already supplies the silhouette on a built-in display.
    var narrow: CGFloat { min(width, 168) }
    var idleHeight: CGFloat { min(height * 43 / 48, 43) }
    var wide: CGFloat { max(528, width + 224) }

    init(_ screen: NSScreen) {
        let l = screen.auxiliaryTopLeftArea ?? .zero
        let r = screen.auxiliaryTopRightArea ?? .zero
        let gap = r.minX - l.maxX
        let hasCutout = screen.safeAreaInsets.top > 0 && gap > 0 && gap < 400
        x = hasCutout ? (l.maxX + r.minX) / 2 : screen.frame.midX
        y = screen.frame.maxY
        width = hasCutout ? gap : 168
        height = hasCutout ? screen.safeAreaInsets.top : max(20, NSStatusBar.system.thickness)
    }
}

struct TinyOrb: View {
    var body: some View {
        Circle().fill(LinearGradient(colors: [Color(rgb: 0xb698ff), Color(rgb: 0x5067ff), Color(rgb: 0x47f3ff)],
                                    startPoint: .topTrailing, endPoint: .bottomLeading))
            .overlay(Circle().fill(RadialGradient(colors: [.white, .white.opacity(0.35), .clear],
                                                  center: UnitPoint(x: 0.32, y: 0.25), startRadius: 0, endRadius: 10)))
            .overlay(Circle().stroke(.white.opacity(0.42), lineWidth: 0.7))
            .frame(width: 17, height: 17).shadow(color: .blue.opacity(0.6), radius: 5)
    }
}
final class NotchPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class NotchController: ObservableObject {
    let model: Model
    let panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    @Published var cutout: Cutout
    @Published var expanded = false
    @Published private(set) var result = ""
    @Published private(set) var quote = ""
    @Published private(set) var elapsed = 0
    private var until = Date.distantPast
    private var hoverStart: Date?
    private var timer: Timer?
    private var isLarge = false
    private var suppression = false

    init(_ model: Model) {
        self.model = model
        cutout = Cutout(Self.screen())
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let view = NSHostingView(rootView: Island(notch: self, model: model, input: model.input))
        view.sizingOptions = []
        panel.contentView = view
        panel.isExcludedFromWindowsMenu = true
        position()
        timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in self?.tick() }
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }
    static func screen() -> NSScreen {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.screens.first!
    }
    @objc func screenChanged() {
        guard !NSScreen.screens.isEmpty else { return }
        cutout = Cutout(Self.screen())
        position()
    }
    func position() {
        let width = (isLarge ? cutout.wide : cutout.narrow) + 128
        let height = (isLarge ? 310 : cutout.height) + 46
        panel.setFrame(NSRect(x: cutout.x - width/2, y: cutout.y - height, width: width, height: height), display: true)
        panel.orderFrontRegardless()
    }
    func reveal(for seconds: TimeInterval = 1.0) {
        suppression = false
        until = Date().addingTimeInterval(seconds)
        if !isLarge {
            isLarge = true
            position()
        }
        if !expanded {
            model.input.refresh()
            withAnimation(.spring(response: 0.34, dampingFraction: 0.94)) { expanded = true }
        }
    }
    func clearResult() { result = ""; quote = ""; elapsed = 0 }
    func message(_ text: String) {
        elapsed = model.response == text ? max(1, Int((ProcessInfo.processInfo.systemUptime - model.startedAt) * 1000)) : 0
        quote = model.noticeQuote
        result = text
        reveal(for: (text.count + quote.count > 120) ? 12 : 6)
    }
    func ending() {
        if model.input.mode == nil && result.isEmpty { until = Date().addingTimeInterval(0.4) }
    }
    func fold() {
        guard expanded else { return }
        withAnimation(.easeInOut(duration: 0.27)) { expanded = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { [weak self] in
            guard let self, !self.expanded else { return }
            self.clearResult()
            self.isLarge = false
            self.position()
        }
    }
    func click() {
        if !result.isEmpty {
            model.reader.stopSpeaking(at: .immediate)
            suppression = true
            fold()
            if model.noticeOpensPermissions { model.input.settings("Accessibility") }
        } else if !model.processing { toggle(.agent) }
    }
    func toggle(_ mode: Mode) {
        if model.input.mode != nil { model.input.stop(); return }
        clearResult()
        reveal(for: 4)
        model.input.refresh()
        if model.input.ready { model.begin(mode) }
        else {
            reveal(for: 18)
            NSApp.activate(ignoringOtherApps: true)
            model.input.requestAccess()
        }
    }
    var contentHeight: CGFloat {
        if !expanded { return cutout.idleHeight }
        let input = model.input
        let words = input.mode != nil ? input.transcript : (model.processing ? model.requestText : quote)
        let reply = model.processing ? "Working…" : result
        if words.isEmpty && reply.isEmpty { return input.mode == nil ? 96 : 125 }
        return NotchLayout.height(quote: words, reply: reply)
    }
    private func tick() {
        let now = Date()
        let mouse = NSEvent.mouseLocation
        let distance = abs(mouse.x - cutout.x)
        let depth = cutout.y - mouse.y
        // A slim hover target below the camera keeps it reachable without
        // drawing on top of the app underneath or intercepting its clicks.
        let inside = depth >= 0 && depth < (expanded ? contentHeight : cutout.height + 4)
            && distance < (expanded ? cutout.wide : cutout.narrow)/2
        let acceptsClicks = inside && expanded
        if panel.ignoresMouseEvents == acceptsClicks { panel.ignoresMouseEvents = !acceptsClicks }
        if model.input.mode != nil || model.processing {
            if !expanded { reveal() }
            until = max(until, now.addingTimeInterval(0.2))
            return
        }
        if !inside { hoverStart = nil; suppression = false }
        if inside && !suppression && result.isEmpty {
            if hoverStart == nil { hoverStart = now }
            if let start = hoverStart, now.timeIntervalSince(start) >= 0.35 {
                if !expanded { reveal(for: 0.55) }
                else { until = max(until, now.addingTimeInterval(0.45)) }
            }
        }
        if inside && !result.isEmpty { until = max(until, now.addingTimeInterval(0.8)) }
        if expanded && now >= until { suppression = inside; fold() }
    }
}

struct IslandShape: Shape {
    var radius: CGFloat
    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.height/2)
        let w = rect.width, h = rect.height, e: CGFloat = 31
        var p = Path()
        p.move(to: CGPoint(x: e-r, y: 0))
        p.addLine(to: CGPoint(x: w-e+r, y: 0))
        p.addCurve(to: .init(x: w-e, y: r), control1: .init(x: w-e+r*0.44,y: 0), control2: .init(x: w-e,y: r*0.44))
        p.addLine(to: .init(x: w-e, y: h-r))
        p.addCurve(to: .init(x: w-e-r,y:h), control1:.init(x:w-e,y:h-r*0.44), control2:.init(x:w-e-r*0.44,y:h))
        p.addLine(to: .init(x:e+r,y:h))
        p.addCurve(to: .init(x:e,y:h-r),control1:.init(x:e+r*0.44,y:h),control2:.init(x:e,y:h-r*0.44))
        p.addLine(to: .init(x:e,y:r))
        p.addCurve(to:.init(x:e-r,y:0),control1:.init(x:e,y:r*0.44),control2:.init(x:e-r*0.44,y:0))
        return p
    }
}

struct ParticleOrb: View {
    var level: Double
    var settled: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1/30)) { clock in
            Canvas { context, size in
                let t = clock.date.timeIntervalSinceReferenceDate * 2
                for i in 0..<96 {
                    let y = 1.0 - (Double(i) + 0.5)/48
                    let radial = sqrt(1-y*y)
                    let phase = Double(i) * 2.399963 + t
                    let depth = cos(phase) * radial
                    let strength = max(0, (depth + 1) * 0.5)
                    let r = 6.2 + level * 1.4 * sin(phase * 2 + t)
                    let x = 8 + radial * sin(phase) * r
                    let yy = 8 + y * r * (settled ? 0.83 : 1)
                    let intensity = settled ? (0.22 + 0.68 * max(0, y * -1)) : 0.4 + level * 0.6
                    let dot = CGRect(x: x, y: yy, width: 0.65 + strength*0.5, height: 0.65 + strength*0.5)
                    context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(strength * intensity)))
                }
            }
        }.frame(width: 17, height: 17)
    }
}

struct Island: View {
    @ObservedObject var notch: NotchController
    @ObservedObject var model: Model
    @ObservedObject var input: VoiceInput
    var words: String {
        if input.mode != nil { return input.transcript }
        return model.processing ? model.requestText : notch.quote
    }
    var response: String {
        if input.mode != nil {
            if input.finishing || model.testActive { return input.audioStatus }
            if let held = model.hold { return held == .agent ? "Release to run" : "Release Fn to type" }
            return input.mode == .agent ? input.audioStatus : "Click to finish dictation"
        }
        if model.processing { return "Working…" }
        if !notch.result.isEmpty { return notch.result }
        if !input.ready { return "Click to enable voice input" }
        return model.shortcuts ? "Hold Fn to dictate or Right Option to ask" : "Click to talk"
    }
    var text: String { words.isEmpty ? response : "“" + words + "”  " + response }

    var body: some View {
        let expanded = notch.expanded
        let shape = IslandShape(radius: expanded ? 30 : min(14, notch.cutout.idleHeight * 0.32))
        let hasResult = !notch.result.isEmpty
        let tint = expanded ? Color(rgb: 0x081012) : Color.black
        let height = notch.contentHeight
        ZStack(alignment: .top) {
            shape.fill(LinearGradient(stops: [.init(color: .black, location: 0.12), .init(color: tint, location: 1)],
                                      startPoint: .top, endPoint: .bottom))
                .overlay(shape.stroke(.white.opacity(expanded ? 0.085 : 0), lineWidth: 0.6))
                .shadow(color: .black.opacity(expanded ? 0.45 : 0.24),
                        radius: expanded ? 19 : 13, y: expanded ? 9 : 5)
            if expanded {
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        ParticleOrb(level: input.level, settled: hasResult || input.finishing || model.processing)
                        Text("Sotto").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        if input.mode != nil && !input.finishing {
                            HStack(spacing: 3) {
                                ForEach(0..<12, id: \.self) { i in
                                    Capsule().fill(Color.cyan.opacity(0.85)).frame(width: 2.5, height: 3 + 15 * input.level * (0.65 + 0.35 * sin(Double(i) * 1.7)))
                                }
                            }.frame(height: 20)
                        } else if notch.elapsed > 0 {
                            Text("\(notch.elapsed) ms").font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.52))
                        }
                    }.frame(height: 37)
                    ScrollViewReader { scroll in
                        ScrollView(.vertical) {
                            VStack(alignment: .leading, spacing: 10) {
                                if !words.isEmpty {
                                    Text("“" + words + "”").font(.system(size: 17, weight: .regular).italic())
                                        .foregroundStyle(.white.opacity(0.85)).lineSpacing(3)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if hasResult { Rectangle().fill(.white.opacity(0.12)).frame(height: 1) }
                                }
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    if hasResult && !words.isEmpty {
                                        Image(systemName: "arrow.turn.down.right").foregroundStyle(.cyan)
                                    }
                                    Text(response).font(.system(size: hasResult ? 16 : 14, weight: .medium))
                                        .lineSpacing(3).foregroundStyle(.white.opacity(hasResult ? 1 : 0.78))
                                        .fixedSize(horizontal: false, vertical: true)
                                }.id("reply")
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.scrollBounceBehavior(.basedOnSize)
                        .onChange(of: text, initial: true) { _,_ in
                            DispatchQueue.main.async { scroll.scrollTo("reply", anchor: input.mode == nil ? .top : .bottom) }
                        }
                    }
                }.padding(.horizontal, 62).padding(.bottom, 15)
                    .frame(width: notch.cutout.wide+62, height: height, alignment: .topLeading)
                    .transition(.opacity.animation(.easeOut(duration: 0.14)))
            }
        }
        .frame(width: (expanded ? notch.cutout.wide : notch.cutout.narrow) + 62, height: height, alignment: .top)
        .contentShape(shape).onTapGesture { notch.click() }
        .accessibilityElement(children: .ignore).accessibilityLabel(expanded ? text : "Sotto, click to talk")
        .accessibilityAddTraits(.isButton).accessibilityAction { notch.click() }
        .animation(expanded ? .spring(response: 0.34, dampingFraction: 0.94) : .easeInOut(duration: 0.27), value: height)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea().environment(\.colorScheme, .dark)
    }
}
