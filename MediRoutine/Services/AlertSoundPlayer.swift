import Foundation
import AVFoundation

/// Plays an audible chime (and optionally a spoken reminder) when a notification arrives
/// while the app is open. The system notification sound is unreliable in the Simulator,
/// so this goes through the app's own audio output, the same path the voice assistant uses.
final class AlertSoundPlayer {
    static let shared = AlertSoundPlayer()

    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()
    private lazy var chimeData: Data = Self.makeChimeWAV()

    private init() {}

    func playAlert(spokenText: String? = nil) {
        do {
            let player = try AVAudioPlayer(data: chimeData)
            player.volume = 1.0
            player.prepareToPlay()
            player.play()
            self.player = player
        } catch {
            print("Unable to play alert chime: \(error.localizedDescription)")
        }

        guard let spokenText, !spokenText.isEmpty else { return }
        // Start speaking just after the chime finishes.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self else { return }
            if self.synthesizer.isSpeaking {
                self.synthesizer.stopSpeaking(at: .immediate)
            }
            let utterance = AVSpeechUtterance(string: spokenText)
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            self.synthesizer.speak(utterance)
        }
    }

    // MARK: - Chime Generation

    /// Builds a short two-note chime as 16-bit mono PCM WAV data, so no audio asset is needed.
    private static func makeChimeWAV() -> Data {
        let sampleRate = 44_100.0
        let notes: [(frequency: Double, duration: Double)] = [(880, 0.22), (1318.5, 0.38)]

        var samples: [Int16] = []
        for note in notes {
            let count = Int(sampleRate * note.duration)
            for i in 0..<count {
                let t = Double(i) / sampleRate
                // Quick attack, exponential decay, so each note sounds like a bell rather than a beep.
                let attack = min(1.0, t / 0.01)
                let decay = exp(-t * 6.0)
                let value = sin(2 * .pi * note.frequency * t) * attack * decay * 0.8
                samples.append(Int16(value * Double(Int16.max)))
            }
        }

        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        var wav = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { wav.append(contentsOf: $0) }
        }
        wav.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36) + dataSize)
        wav.append(contentsOf: Array("WAVE".utf8))
        wav.append(contentsOf: Array("fmt ".utf8))
        append(UInt32(16))               // fmt chunk size
        append(UInt16(1))                // PCM
        append(UInt16(1))                // mono
        append(UInt32(sampleRate))       // sample rate
        append(UInt32(sampleRate) * 2)   // byte rate
        append(UInt16(2))                // block align
        append(UInt16(16))               // bits per sample
        wav.append(contentsOf: Array("data".utf8))
        append(dataSize)
        samples.forEach { append($0) }
        return wav
    }
}
