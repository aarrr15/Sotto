import AVFoundation
import whisper

// Hold at most the current utterance in memory. The tap can be called
// concurrently with key-up, so seal it before closing the recognition stream.
final class AudioCapture {
    let rate: Double
    private let lock = NSLock()
    private var closed = false
    private var mono = [Float]()
    private var peak: Float = 0
    private var activeSamples = 0

    init(rate: Double) {
        self.rate = rate
        mono.reserveCapacity(Int(rate * 6))
    }

    @discardableResult
    func append(_ buffer: AVAudioPCMBuffer, forward: () -> Void = {}) -> Double? {
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard !closed else { return nil }
        let n = Int(buffer.frameLength)
        var strongest: Float = -1
        var channel = 0
        for c in 0..<Int(buffer.format.channelCount) {
            var sum: Float = 0
            for i in 0..<n {
                let x = channels[c][i * buffer.stride]
                sum += x * x
            }
            if sum > strongest { strongest = sum; channel = c }
        }
        let rms = sqrt(max(0, strongest) / Float(n))
        if rms > 0.0005 { activeSamples += n }
        for i in 0..<n {
            let x = channels[channel][i * buffer.stride]
            peak = max(peak, abs(x))
            mono.append(x)
        }
        forward()
        return Double(rms)
    }

    func seal() -> Utterance {
        lock.lock()
        defer { lock.unlock() }
        closed = true
        return Utterance(rate: rate, samples: mono, peak: peak, activeSamples: activeSamples)
    }
}

struct Utterance {
    let rate: Double
    let samples: [Float]
    let peak: Float
    let activeSamples: Int
    var seconds: Double { Double(samples.count) / rate }
    var hasSignal: Bool { peak >= 0.001 && Double(activeSamples) / rate >= 0.06 }

    func converted() throws -> [Float] {
        guard !samples.isEmpty,
              let source = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let target = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1),
              let converter = AVAudioConverter(from: source, to: target),
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(samples.count)),
              let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: AVAudioFrameCount(seconds * 16000) + 1024)
        else { throw LocalError.conversion }
        input.frameLength = input.frameCapacity
        let gain = min(24, 0.85 / max(peak, 0.001))
        let data = input.floatChannelData![0]
        for i in samples.indices { data[i] = samples[i] * gain }
        var sent = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, state in
            if sent { state.pointee = .endOfStream; return nil }
            sent = true
            state.pointee = .haveData
            return input
        }
        guard status != .error, error == nil, output.frameLength > 0 else { throw LocalError.conversion }
        // Pad short commands without keeping the physical microphone open.
        var frames = Array(UnsafeBufferPointer(start: output.floatChannelData![0], count: Int(output.frameLength)))
        frames += [Float](repeating: 0, count: max(4000, 19200 - frames.count))
        return frames
    }
}

enum LocalError: Error { case conversion, missingModel, decoder }

enum LocalSpeech {
    static let queue = DispatchQueue(label: "sotto.transcribe", qos: .userInitiated)
    static func decode(_ audio: Utterance, model: URL?) throws -> String {
        guard audio.hasSignal else { return "" }
        let frames = try audio.converted()
        var settings = whisper_context_default_params()
        settings.use_gpu = false
        guard let model, let ctx = whisper_init_from_file_with_params(model.path, settings) else {
            throw LocalError.missingModel
        }
        defer { whisper_free(ctx) }
        var params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        params.print_progress = false
        params.print_realtime = false
        params.print_timestamps = false
        params.print_special = false
        params.no_context = true
        params.no_timestamps = true
        params.suppress_blank = true
        params.temperature_inc = 0
        params.n_threads = 4
        let code = frames.withUnsafeBufferPointer { buffer in
            whisper_full(ctx, params, buffer.baseAddress, Int32(buffer.count))
        }
        guard code == 0 else { throw LocalError.decoder }
        var text = ""
        for i in 0..<whisper_full_n_segments(ctx) {
            if let part = whisper_full_get_segment_text(ctx, i) { text += String(cString: part) }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
