import AppKit
import Speech
import AVFoundation

final class VoiceInput: ObservableObject {
    @Published private(set) var mode: Mode?
    @Published private(set) var transcript = ""
    @Published private(set) var level = 0.0
    @Published private(set) var finishing = false
    @Published var mic = AVCaptureDevice.authorizationStatus(for: .audio)
    @Published var speech = SFSpeechRecognizer.authorizationStatus()
    @Published var accessibility = AXIsProcessTrusted()
    var finishTime: TimeInterval?
    var autoFinish = false
    private var lastPhrase = UUID()
    private var session = UUID()
    private var engine: AVAudioEngine?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    var onFinish: (Mode, String) -> Void = { _,_ in }
    var onError: (String) -> Void = { _ in }
    var onEnd: () -> Void = {}
    var ready: Bool { mic == .authorized && speech == .authorized }

    func refresh() {
        mic = AVCaptureDevice.authorizationStatus(for: .audio)
        speech = SFSpeechRecognizer.authorizationStatus()
        accessibility = AXIsProcessTrusted()
    }
    func requestAccess() {
        refresh()
        if mic == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { ok in
                DispatchQueue.main.async {
                    self.refresh()
                    if ok { self.requestAccess() }
                }
            }
        } else if mic != .authorized { settings("Microphone") }
        else if speech == .notDetermined {
            SFSpeechRecognizer.requestAuthorization { _ in DispatchQueue.main.async { self.refresh() } }
        } else if speech != .authorized { settings("SpeechRecognition") }
    }
    func settings(_ pane: String) {
        if pane == "Accessibility" {
            let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(opts)
            refresh()
        }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane) {
            NSWorkspace.shared.open(url)
        }
    }
    @Published private(set) var device = ""
    @Published private(set) var audioStatus = ""
    @Published private(set) var report = ""
    private var capture: AudioCapture?
    private var recorded: Utterance?
    private var english = false
    private var ended = false
    private var retrying = false
    private var appleError: String?
    private var lastSound: TimeInterval?
    private var firstSound: TimeInterval?
    private var best = SpeechText()

    func start(_ kind: Mode, language: String, offline: Bool, punctuation: Bool, vocabulary: [String]) {
        guard mode == nil else { return }
        let apple = SFSpeechRecognizer(locale: Locale(identifier: language))
        english = language.lowercased().hasPrefix("en")
        let canStream = apple?.isAvailable == true && (!offline || apple?.supportsOnDeviceRecognition == true)
        guard canStream || english else {
            onError("Speech recognition isn’t available for that language. Check Dictation in System Settings.")
            return
        }
        let token = UUID()
        session = token
        finishTime = nil
        transcript = ""
        report = ""
        audioStatus = "Starting microphone…"
        appleError = nil
        best = SpeechText()
        ended = false
        retrying = false
        firstSound = nil
        lastSound = nil
        mode = kind
        device = AVCaptureDevice.default(for: .audio)?.localizedName ?? "System input"

        let audio = AVAudioEngine()
        let input = audio.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0, format.commonFormat == .pcmFormatFloat32 else {
            fail("No usable microphone signal. Check System Settings → Sound → Input.")
            return
        }
        let collector = AudioCapture(rate: format.sampleRate)
        capture = collector
        let stream = canStream ? SFSpeechAudioBufferRecognitionRequest() : nil
        stream?.shouldReportPartialResults = true
        stream?.requiresOnDeviceRecognition = offline
        stream?.addsPunctuation = punctuation && kind == .dictate
        stream?.taskHint = kind == .dictate ? .dictation : .unspecified
        stream?.contextualStrings = Array(vocabulary.prefix(90))
        request = stream
        engine = audio
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let rms = collector.append(buffer, forward: { stream?.append(buffer) }) else { return }
            DispatchQueue.main.async {
                guard let self, self.session == token, !self.finishing else { return }
                self.level = self.level * 0.4 + min(1, rms * 35) * 0.6
                let now = ProcessInfo.processInfo.systemUptime
                if rms > 0.002 {
                    self.lastSound = now
                    if self.firstSound == nil { self.firstSound = now }
                }
                self.audioStatus = self.firstSound == nil ? "Listening…" : "Receiving audio"
                if self.autoFinish, let first = self.firstSound, let last = self.lastSound,
                   last - first > 0.12, now - last > 1.55 { self.stop() }
            }
        }
        // Capture immediately. Apple Speech can consume queued buffers while it starts.
        do { audio.prepare(); try audio.start() }
        catch { fail("Microphone failed to start. " + error.localizedDescription); return }
        if let stream, let apple {
            recognizer = apple
            task = apple.recognitionTask(with: stream) { [weak self] response, error in
                DispatchQueue.main.async {
                    guard let self, self.session == token, !self.retrying else { return }
                    if let result = response {
                        let value = result.bestTranscription.formattedString.trimmed
                        self.best.receive(value, final: result.isFinal)
                        if !value.isEmpty && value != self.transcript && self.autoFinish {
                            let phrase = UUID()
                            self.lastPhrase = phrase
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
                                guard let self, self.session == token, self.lastPhrase == phrase,
                                      ProcessInfo.processInfo.systemUptime - (self.lastSound ?? 0) > 1.0 else { return }
                                self.stop()
                            }
                        }
                        self.transcript = self.best.value
                    }
                    if let error { self.appleError = error.localizedDescription }
                    if response?.isFinal == true || error != nil {
                        self.ended = true
                        // An early empty result must never stop a held microphone.
                        if self.finishing { self.resolve() }
                    }
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.session == token, !self.finishing, self.audioStatus == "Starting microphone…" else { return }
            self.fail("No audio frames from \(self.device). Check Sound → Input, then try again.")
        }
        if autoFinish {
            DispatchQueue.main.asyncAfter(deadline: .now() + 9) { [weak self] in
                guard let self, self.session == token, self.transcript.isEmpty else { return }
                self.stop()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 59) { [weak self] in
            if self?.session == token { self?.stop() }
        }
    }

    func stop() {
        guard mode != nil, !finishing else { return }
        finishTime = ProcessInfo.processInfo.systemUptime
        finishing = true
        audioStatus = "Transcribing…"
        let token = session
        endAudio()
        if ended || task == nil { resolve(); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.session == token else { return }
            self.resolve()
        }
    }

    private func endAudio() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        if let capture {
            let audio = capture.seal()
            self.capture = nil
            recorded = audio
            let db = Int(20 * log10(max(0.000001, audio.peak)))
            report = "\(device) · \(Int(audio.rate)) Hz · \(String(format: "%.1f", audio.seconds)) s · peak \(db) dBFS"
        }
        request?.endAudio()
        request = nil
    }

    private func resolve() {
        guard finishing, !retrying, let audio = recorded, let mode else { return }
        if !best.value.isEmpty && (best.confirmed || (mode == .dictate && !ended)) {
            complete(best.value, via: "Apple Speech")
            return
        }
        if !english || !audio.hasSignal {
            if mode == .dictate && !best.value.isEmpty { complete(best.value, via: "Apple Speech"); return }
            explainFailure(audio)
            return
        }
        retrying = true
        task?.cancel()
        task = nil
        audioStatus = "Transcribing on this Mac…"
        let token = session
        let url = Bundle.main.url(forResource: "model", withExtension: "bin")
        LocalSpeech.queue.async { [weak self] in
            let output = Result { try LocalSpeech.decode(audio, model: url) }
            DispatchQueue.main.async {
                guard let self, self.session == token else { return }
                if case let .success(value) = output, !value.isEmpty {
                    self.complete(value, via: "Whisper")
                } else if mode == .dictate && !self.best.value.isEmpty {
                    self.complete(self.best.value, via: "Apple Speech")
                } else if case .failure = output {
                    self.fail("Audio received, but the local transcription model couldn’t run.")
                } else { self.explainFailure(audio) }
            }
        }
    }

    private func explainFailure(_ audio: Utterance) {
        if audio.samples.isEmpty { fail("No microphone frames arrived. Check Sound → Input.") }
        else if audio.seconds < 0.22 { fail("Recording was too short. Hold the key until you finish speaking.") }
        else if !audio.hasSignal { fail("\(device) was silent or too quiet. Check your input level.") }
        else if !english, let appleError { fail("Audio received. " + appleError) }
        else { fail("Audio reached Sotto, but the words weren’t clear. Check the dictation language.") }
    }

    func cancel() {
        session = UUID()
        endAudio()
        task?.cancel()
        task = nil
        recorded = nil
        recognizer = nil
        mode = nil
        level = 0
        finishing = false
        retrying = false
        transcript = ""
        best = SpeechText()
        onEnd()
    }
    private func fail(_ message: String) {
        cancel()
        onError(message)
    }
    private func complete(_ text: String, via engineName: String) {
        guard let kind = mode else { return }
        report += " · " + engineName
        cancel()
        onFinish(kind, text)
    }
}
