import AVFoundation
@main enum Transcription {
    static func main() throws {
        let file = try AVAudioFile(forReading: URL(fileURLWithPath: CommandLine.arguments[1]))
        let format = file.processingFormat
        let capture = AudioCapture(rate: format.sampleRate)
        let block = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024)!
        let silence = AudioCapture(rate: format.sampleRate)
        block.frameLength = 1024
        for i in 0..<1024 { block.floatChannelData![0][i] = 0 }
        for _ in 0..<60 { silence.append(block) }
        precondition(!silence.seal().hasSignal)
        while file.framePosition < file.length {
            try file.read(into: block)
            capture.append(block)
        }
        let signal = capture.seal()
        precondition(signal.hasSignal && capture.append(block) == nil)
        let result = try LocalSpeech.decode(signal, model: URL(fileURLWithPath: CommandLine.arguments[2]))
        print("Input: \(format.sampleRate) Hz, \(signal.samples.count) frames, peak \(signal.peak)")
        print("Transcript: \(result)")
        let words = result.lowercased().split(whereSeparator: { !$0.isLetter }).joined(separator: " ")
        guard words == "the quick brown fox jumps over the lazy dog" else { exit(2) }
        print("Transcription, silence and key-up checks passed")
    }
}
