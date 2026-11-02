import Foundation
import AVFoundation
import Speech

/// Microphone recording (16 kHz mono WAV for Whisper/Gemini), live on-device-style
/// recognition via Apple Speech (partial text + silence detection), and text-to-speech.
@MainActor
final class SpeechService: NSObject, AVSpeechSynthesizerDelegate {
    struct RecordingResult {
        let wavURL: URL
        /// Last live transcript from Apple Speech (may be empty or unavailable for some languages).
        let appleTranscript: String
        /// False when the microphone only captured silence, so we never send it to Whisper (it hallucinates on silence).
        let hadSpeech: Bool
    }

    // Callbacks (always delivered on the main actor)
    var onPartialTranscript: (@MainActor (String) -> Void)?
    var onSilenceTimeout: (@MainActor () -> Void)?
    var onSpeakingChanged: (@MainActor (Bool) -> Void)?

    private let synthesizer = AVSpeechSynthesizer()

    private var audioEngine: AVAudioEngine?
    private var writer: WAVWriter?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var wavURL: URL?
    private var latestTranscript = ""
    private var silenceTask: Task<Void, Never>?
    private var maxDurationTask: Task<Void, Never>?
    private var levelMonitorTask: Task<Void, Never>?

    /// Stop automatically this long after the last recognized word.
    private let silenceInterval: Duration = .seconds(2)
    /// Stop this long after the microphone level drops back to silence (works even when Apple Speech is unavailable).
    private let quietSecondsToStop: TimeInterval = 1.8
    /// Give up if nothing at all is said within this time.
    private let noSpeechSecondsToStop: TimeInterval = 10
    /// Safety cap for a single question.
    private let maxRecordingDuration: Duration = .seconds(45)

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    var isRecording: Bool { audioEngine != nil }

    // MARK: - Recording

    func startRecording(language: AppLanguage) async throws {
        stopSpeaking()
        await cancelRecording()

        guard await AVAudioApplication.requestRecordPermission() else {
            throw VoiceAssistantError.permissionDenied("Microphone")
        }
        // Speech permission is optional: without it we still record and use Whisper.
        let speechAllowed = await Self.requestSpeechAuthorization()

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
        } catch {
            throw VoiceAssistantError.audioFailure(error.localizedDescription)
        }

        let engine = AVAudioEngine()
        let inputFormat = engine.inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw VoiceAssistantError.audioFailure("No microphone input is available.")
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString).wav")
        let writer = try WAVWriter(url: url, inputFormat: inputFormat)

        var liveRequest: SFSpeechAudioBufferRecognitionRequest?
        if speechAllowed,
           let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language.code)),
           recognizer.isAvailable {
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, _ in
                guard let text = result?.bestTranscription.formattedString else { return }
                Task { @MainActor in self?.handlePartial(text) }
            }
            liveRequest = request
        }

        let request = liveRequest
        engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { buffer, _ in
            writer.append(buffer)
            request?.append(buffer)
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            recognitionTask?.cancel()
            recognitionTask = nil
            writer.finish()
            try? FileManager.default.removeItem(at: url)
            throw VoiceAssistantError.audioFailure(error.localizedDescription)
        }

        audioEngine = engine
        self.writer = writer
        recognitionRequest = liveRequest
        wavURL = url
        latestTranscript = ""

        levelMonitorTask = Task { [weak self, writer, quietSecondsToStop, noSpeechSecondsToStop] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self, self.isRecording else { return }
                let (quiet, elapsed) = writer.quietAndElapsedSeconds()
                // `quiet` is nil until the user has said something.
                let finishedSpeaking = quiet.map { $0 >= quietSecondsToStop } ?? false
                let neverSpoke = quiet == nil && elapsed >= noSpeechSecondsToStop
                if finishedSpeaking || neverSpoke {
                    self.onSilenceTimeout?()
                    return
                }
            }
        }

        maxDurationTask = Task { [weak self, maxRecordingDuration] in
            try? await Task.sleep(for: maxRecordingDuration)
            guard !Task.isCancelled else { return }
            self?.onSilenceTimeout?()
        }
    }

    /// Stops capturing and returns the recorded audio. Returns nil when nothing was being recorded.
    func stopRecording() -> RecordingResult? {
        guard let engine = audioEngine, let writer, let url = wavURL else { return nil }
        let transcript = latestTranscript
        teardownCapture(engine: engine)
        let hadSpeech = writer.peakAmplitude >= WAVWriter.speechThreshold || !transcript.isEmpty
        writer.finish()
        return RecordingResult(wavURL: url, appleTranscript: transcript, hadSpeech: hadSpeech)
    }

    func cancelRecording() async {
        guard let engine = audioEngine else { return }
        let url = wavURL
        teardownCapture(engine: engine)
        writer?.finish()
        if let url { try? FileManager.default.removeItem(at: url) }
        writer = nil
        wavURL = nil
    }

    private func teardownCapture(engine: AVAudioEngine) {
        silenceTask?.cancel()
        maxDurationTask?.cancel()
        levelMonitorTask?.cancel()
        silenceTask = nil
        maxDurationTask = nil
        levelMonitorTask = nil
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        audioEngine = nil
    }

    private func handlePartial(_ text: String) {
        guard isRecording else { return }
        latestTranscript = text
        onPartialTranscript?(text)

        // Restart the silence countdown every time new words arrive.
        silenceTask?.cancel()
        silenceTask = Task { [weak self, silenceInterval] in
            try? await Task.sleep(for: silenceInterval)
            guard !Task.isCancelled else { return }
            self?.onSilenceTimeout?()
        }
    }

    private static func requestSpeechAuthorization() async -> Bool {
        if SFSpeechRecognizer.authorizationStatus() == .authorized { return true }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    // MARK: - Text to speech

    func speak(_ text: String, languageCode: String) {
        stopSpeaking()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: languageCode)
            ?? AVSpeechSynthesisVoice(language: "en-IN")
            ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onSpeakingChanged?(true) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onSpeakingChanged?(false) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onSpeakingChanged?(false) }
    }
}

// MARK: - WAV Writer

/// Converts microphone buffers to 16 kHz mono 16-bit PCM and writes them to a WAV file.
/// `append` is called from the audio thread, so all state is guarded by a lock.
final class WAVWriter: @unchecked Sendable {
    /// Peak sample amplitude (of 32767) below which a recording is treated as silence.
    static let speechThreshold: Int16 = 500
    /// Higher bar used to decide the user is still talking, so steady background noise doesn't keep the mic open.
    static let endOfSpeechThreshold: Int16 = 1200

    private let lock = NSLock()
    private var file: AVAudioFile?
    private let converter: AVAudioConverter
    private let outputFormat: AVAudioFormat
    private var peak: Int16 = 0
    private let startedAt = ProcessInfo.processInfo.systemUptime
    private var lastLoudAt: TimeInterval?

    var peakAmplitude: Int16 {
        lock.lock(); defer { lock.unlock() }
        return peak
    }

    /// Seconds since the level was last above the speech threshold (nil if it never was),
    /// plus total seconds since recording started.
    func quietAndElapsedSeconds() -> (quiet: TimeInterval?, elapsed: TimeInterval) {
        lock.lock(); defer { lock.unlock() }
        let now = ProcessInfo.processInfo.systemUptime
        return (lastLoudAt.map { now - $0 }, now - startedAt)
    }

    init(url: URL, inputFormat: AVAudioFormat) throws {
        guard let output = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true),
              let converter = AVAudioConverter(from: inputFormat, to: output)
        else { throw VoiceAssistantError.audioFailure("Unsupported microphone format.") }
        self.outputFormat = output
        self.converter = converter
        do {
            file = try AVAudioFile(forWriting: url, settings: output.settings, commonFormat: .pcmFormatInt16, interleaved: true)
        } catch {
            throw VoiceAssistantError.audioFailure(error.localizedDescription)
        }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock(); defer { lock.unlock() }
        guard let file else { return }

        let ratio = outputFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let converted = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: capacity) else { return }

        var supplied = false
        var conversionError: NSError?
        let status = converter.convert(to: converted, error: &conversionError) { _, inputStatus in
            if supplied {
                inputStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            inputStatus.pointee = .haveData
            return buffer
        }
        guard status != .error, converted.frameLength > 0, let samples = converted.int16ChannelData?[0] else { return }

        var bufferPeak: Int16 = 0
        for index in 0..<Int(converted.frameLength) {
            let magnitude = samples[index] == .min ? Int16.max : abs(samples[index])
            if magnitude > bufferPeak { bufferPeak = magnitude }
        }
        if bufferPeak > peak { peak = bufferPeak }
        if bufferPeak >= Self.endOfSpeechThreshold { lastLoudAt = ProcessInfo.processInfo.systemUptime }
        try? file.write(from: converted)
    }

    /// Closes the file (AVAudioFile finalizes the WAV header on release).
    func finish() {
        lock.lock(); defer { lock.unlock() }
        file = nil
    }
}
