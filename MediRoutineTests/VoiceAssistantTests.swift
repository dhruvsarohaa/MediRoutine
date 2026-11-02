import Testing
import Foundation
import AVFoundation
@testable import MediRoutine

// MARK: - Test doubles

/// Intercepts URLSession traffic so the Groq/Gemini request building and parsing can be verified offline.
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?
    nonisolated(unsafe) static var lastRequest: URLRequest?
    nonisolated(unsafe) static var lastBody: Data?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lastRequest = request
        if let stream = request.httpBodyStream {
            stream.open()
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let read = stream.read(&buffer, maxLength: buffer.count)
                if read <= 0 { break }
                data.append(buffer, count: read)
            }
            stream.close()
            Self.lastBody = data
        } else {
            Self.lastBody = request.httpBody
        }
        let (status, data) = Self.handler?(request) ?? (500, Data())
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }
}

struct MockChat: ChatCompleting {
    var result: Result<String, Error>
    func complete(system: String, history: [ChatTurn], userText: String) async throws -> String {
        try result.get()
    }
}

private func makeWAV() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("test-\(UUID().uuidString).wav")
    try Data("RIFFfakewavdata".utf8).write(to: url)
    return url
}

// MARK: - Reply parsing, prompt, safety

struct AssistantReplyTests {
    @Test func parsesStructuredJSON() {
        let raw = #"{"answer":"Take it with food.","category":"Diet","is_emergency":false,"action":"Eat first","language_code":"hi-IN"}"#
        let reply = AssistantReply.parse(raw)
        #expect(reply.answer == "Take it with food.")
        #expect(reply.category == "Diet")
        #expect(reply.isEmergency == false)
        #expect(reply.actionSuggestion == "Eat first")
        #expect(reply.languageCode == "hi-IN")
    }

    @Test func parsesJSONInsideCodeFencesAndStripsMarkdown() {
        let raw = "```json\n{\"answer\":\"**Drink** water.\",\"category\":\"Nonsense\",\"is_emergency\":false,\"action\":\"\"}\n```"
        let reply = AssistantReply.parse(raw)
        #expect(reply.answer == "Drink water.")
        #expect(reply.category == "General Health")   // unknown category falls back
        #expect(reply.actionSuggestion == nil)         // empty action becomes nil
    }

    @Test func plainTextFallsBackToAnswer() {
        let reply = AssistantReply.parse("Just rest and stay hydrated.")
        #expect(reply.answer == "Just rest and stay hydrated.")
        #expect(reply.category == "General Health")
    }

    @Test func emergencyDetectorCatchesEnglishAndHindi() {
        #expect(EmergencyDetector.containsEmergency("I have severe CHEST PAIN right now"))
        #expect(EmergencyDetector.containsEmergency("मुझे सीने में दर्द हो रहा है"))
        #expect(!EmergencyDetector.containsEmergency("Can I take paracetamol with metformin?"))
    }

    @Test func systemPromptIncludesLanguageSafetyAndContext() {
        let prompt = VoicePrompt.system(language: .hindi, healthContext: "Metformin 500mg morning")
        #expect(prompt.contains("hi-IN"))
        #expect(prompt.contains("112"))
        #expect(prompt.contains("JSON"))
        #expect(prompt.contains("Metformin 500mg morning"))
    }

    @Test func missingOrPlaceholderKeyIsRejected() {
        #expect(VoiceAPIKeys.value(for: "DOES_NOT_EXIST") == nil)
    }
}

// MARK: - HTTP layer (stubbed network)

@Suite(.serialized)
struct ProviderHTTPTests {
    @Test func groqChatSendsExpectedRequestAndParsesReply() async throws {
        StubURLProtocol.handler = { _ in
            (200, Data(#"{"choices":[{"message":{"content":"{\"answer\":\"Hi\"}"}}]}"#.utf8))
        }
        let service = GroqService(session: StubURLProtocol.session(), apiKey: { "test-key" })
        let content = try await service.complete(system: "sys", history: [ChatTurn(role: .user, content: "earlier")], userText: "now")

        #expect(content == #"{"answer":"Hi"}"#)
        let request = try #require(StubURLProtocol.lastRequest)
        #expect(request.url?.absoluteString == "https://api.groq.com/openai/v1/chat/completions")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        let body = try #require(StubURLProtocol.lastBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["model"] as? String == GroqService.chatModel)
        let messages = try #require(json["messages"] as? [[String: String]])
        #expect(messages.map { $0["role"] } == ["system", "user", "user"])
        #expect((json["response_format"] as? [String: String])?["type"] == "json_object")
    }

    @Test func groqTranscribeSendsMultipartWAV() async throws {
        StubURLProtocol.handler = { _ in (200, Data(#"{"text":"  namaste doctor  "}"#.utf8)) }
        let wav = try makeWAV()
        defer { try? FileManager.default.removeItem(at: wav) }

        let service = GroqService(session: StubURLProtocol.session(), apiKey: { "test-key" })
        let text = try await service.transcribe(wavURL: wav)

        #expect(text == "namaste doctor")
        let request = try #require(StubURLProtocol.lastRequest)
        #expect(request.url?.path == "/openai/v1/audio/transcriptions")
        #expect(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = String(decoding: try #require(StubURLProtocol.lastBody), as: UTF8.self)
        #expect(body.contains(GroqService.whisperModel))
        #expect(body.contains("filename=\"audio.wav\""))
        #expect(body.contains("RIFFfakewavdata"))
    }

    @Test func groqHTTPErrorSurfacesServerMessage() async throws {
        StubURLProtocol.handler = { _ in (429, Data(#"{"error":{"message":"Rate limit reached"}}"#.utf8)) }
        let service = GroqService(session: StubURLProtocol.session(), apiKey: { "test-key" })
        await #expect(throws: VoiceAssistantError.http(service: "Groq", status: 429, message: "Rate limit reached")) {
            _ = try await service.complete(system: "s", history: [], userText: "q")
        }
    }

    @Test func missingKeyThrowsBeforeAnyNetworkCall() async {
        StubURLProtocol.lastRequest = nil
        let groq = GroqService(session: StubURLProtocol.session(), apiKey: { nil })
        await #expect(throws: VoiceAssistantError.missingAPIKey("Groq")) {
            _ = try await groq.complete(system: "s", history: [], userText: "q")
        }
        #expect(StubURLProtocol.lastRequest == nil)
    }

    @Test func geminiChatUsesHeaderKeyAndParsesParts() async throws {
        StubURLProtocol.handler = { _ in
            (200, Data(#"{"candidates":[{"content":{"parts":[{"text":"{\"answer\":"},{"text":"\"Ok\"}"}]}}]}"#.utf8))
        }
        let service = GeminiService(session: StubURLProtocol.session(), model: { "gemini-test" }, apiKey: { "g-key" })
        let content = try await service.complete(
            system: "sys",
            history: [ChatTurn(role: .assistant, content: "hello")],
            userText: "hi"
        )

        #expect(content == #"{"answer":"Ok"}"#)
        let request = try #require(StubURLProtocol.lastRequest)
        #expect(request.url?.path.hasSuffix("models/gemini-test:generateContent") == true)
        #expect(request.url?.query == nil)   // key must not be in the URL
        #expect(request.value(forHTTPHeaderField: "x-goog-api-key") == "g-key")
        let body = try #require(StubURLProtocol.lastBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let contents = try #require(json["contents"] as? [[String: Any]])
        #expect(contents.map { $0["role"] as? String } == ["model", "user"])   // assistant maps to "model"
    }

    @Test func geminiTranscribeSendsInlineAudio() async throws {
        StubURLProtocol.handler = { _ in (200, Data(#"{"candidates":[{"content":{"parts":[{"text":"hello there"}]}}]}"#.utf8)) }
        let wav = try makeWAV()
        defer { try? FileManager.default.removeItem(at: wav) }

        let service = GeminiService(session: StubURLProtocol.session(), model: { "gemini-test" }, apiKey: { "g-key" })
        let text = try await service.transcribe(wavURL: wav)

        #expect(text == "hello there")
        let body = String(decoding: try #require(StubURLProtocol.lastBody), as: UTF8.self)
        #expect(body.contains("audio\\/wav") || body.contains("audio/wav"))
        #expect(body.contains(Data("RIFFfakewavdata".utf8).base64EncodedString()))
    }
}

// MARK: - Recording level / silence detection (synthetic audio, no microphone needed)

struct WAVWriterTests {
    private let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 1, interleaved: false)!

    private func buffer(amplitude: Float, seconds: Double = 0.1) -> AVAudioPCMBuffer {
        let frames = AVAudioFrameCount(48_000 * seconds)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let samples = buffer.floatChannelData![0]
        for i in 0..<Int(frames) { samples[i] = amplitude * sin(Float(i) * 0.05) }
        return buffer
    }

    private func makeWriter() throws -> (WAVWriter, URL) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("w-\(UUID().uuidString).wav")
        return (try WAVWriter(url: url, inputFormat: format), url)
    }

    @Test func speechThenSilenceIsDetectedAndFileIsValidWAV() async throws {
        let (writer, url) = try makeWriter()
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(writer.quietAndElapsedSeconds().quiet == nil)          // nothing said yet
        for _ in 0..<5 { writer.append(buffer(amplitude: 0.5)) }        // loud "speech"
        let justSpoke = try #require(writer.quietAndElapsedSeconds().quiet)
        #expect(justSpoke < 0.2)
        #expect(writer.peakAmplitude > WAVWriter.endOfSpeechThreshold)

        // The resampler flushes a short tail of the loud signal into the first silent buffers, so feed
        // a few of those first (as the live mic does), then let time pass.
        for _ in 0..<3 { writer.append(buffer(amplitude: 0.001)) }
        try await Task.sleep(for: .milliseconds(400))
        let quiet = try #require(writer.quietAndElapsedSeconds().quiet)
        #expect(quiet >= 0.4)

        writer.finish()
        let data = try Data(contentsOf: url)
        #expect(String(decoding: data.prefix(4), as: UTF8.self) == "RIFF")
        // 0.8s of input at 16 kHz mono 16-bit ~= 25.6 KB of samples + header
        #expect(data.count > 20_000 && data.count < 32_000)
    }

    @Test func backgroundNoiseBelowThresholdNeverCountsAsSpeech() throws {
        let (writer, url) = try makeWriter()
        defer { try? FileManager.default.removeItem(at: url) }
        for _ in 0..<5 { writer.append(buffer(amplitude: 0.01)) }       // ~330/32767 peak
        #expect(writer.quietAndElapsedSeconds().quiet == nil)
        #expect(writer.peakAmplitude < WAVWriter.speechThreshold)
        writer.finish()
    }
}

// MARK: - Live provider checks (skipped automatically when keys / sample audio are missing)

@Suite(.serialized)
struct LiveProviderTests {
    private let sampleWAV = URL(fileURLWithPath: "/tmp/t.wav")   // "Can I take paracetamol with metformin"

    @Test(.enabled(if: VoiceAPIKeys.groq != nil))
    func groqChatReturnsParsableReply() async throws {
        let raw = try await GroqService().complete(
            system: VoicePrompt.system(language: .hindi, healthContext: ""),
            history: [], userText: "मुझे सिरदर्द है, क्या करूं?")
        let reply = AssistantReply.parse(raw)
        #expect(!reply.answer.isEmpty)
        #expect(reply.answer.unicodeScalars.contains { (0x0900...0x097F).contains($0.value) })   // answered in Devanagari
    }

    @Test(.enabled(if: VoiceAPIKeys.gemini != nil))
    func geminiChatReturnsParsableReply() async throws {
        let raw = try await GeminiService().complete(
            system: VoicePrompt.system(language: .english, healthContext: ""),
            history: [], userText: "Can I take paracetamol with metformin?")
        let reply = AssistantReply.parse(raw)
        #expect(!reply.answer.isEmpty)
        #expect(reply.category != "")
    }

    @Test(.enabled(if: VoiceAPIKeys.groq != nil && FileManager.default.fileExists(atPath: "/tmp/t.wav")))
    func groqWhisperTranscribesSpeech() async throws {
        let text = try await GroqService().transcribe(wavURL: sampleWAV).lowercased()
        #expect(text.contains("paracetamol"))
    }

    @Test(.enabled(if: VoiceAPIKeys.gemini != nil && FileManager.default.fileExists(atPath: "/tmp/t.wav")))
    func geminiTranscribesSpeech() async throws {
        let text = try await GeminiService().transcribe(wavURL: sampleWAV).lowercased()
        #expect(text.contains("paracetamol"))
    }

    @Test(.enabled(if: VoiceAPIKeys.groq != nil || VoiceAPIKeys.gemini != nil))
    @MainActor
    func fullEnginePipelineAnswersTypedQuestion() async {
        let engine = VoiceAssistantEngine()
        engine.autoSpeakReplies = false
        engine.ask("Are Jan Aushadhi generic medicines safe?")
        for _ in 0..<1500 where engine.reply.isEmpty && engine.errorMessage == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(engine.errorMessage == nil)
        #expect(!engine.reply.isEmpty)
    }
}

// MARK: - Engine pipeline

@MainActor
struct VoiceAssistantEngineTests {
    private func makeEngine(primary: Result<String, Error>, fallback: Result<String, Error>) -> VoiceAssistantEngine {
        let engine = VoiceAssistantEngine(
            transcribers: [],
            chatProviders: [MockChat(result: primary), MockChat(result: fallback)]
        )
        engine.autoSpeakReplies = false
        return engine
    }

    private func waitUntilSettled(_ engine: VoiceAssistantEngine) async {
        for _ in 0..<200 where engine.isBusy || engine.state == .idle && engine.reply.isEmpty && engine.errorMessage == nil {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func usesPrimaryProviderAndReportsInteraction() async {
        let engine = makeEngine(
            primary: .success(#"{"answer":"Take with food.","category":"Diet","is_emergency":false,"action":"Eat first"}"#),
            fallback: .failure(VoiceAssistantError.emptyResponse("Gemini"))
        )
        var captured: VoiceHealthInteraction?
        engine.onInteraction = { captured = $0 }

        engine.ask("Should I take metformin with food?")
        await waitUntilSettled(engine)

        #expect(engine.reply == "Take with food.")
        #expect(engine.state == .idle)
        #expect(captured?.userQuestion == "Should I take metformin with food?")
        #expect(captured?.category == "Diet")
        #expect(captured?.actionSuggestion == "Eat first")
    }

    @Test func fallsBackToSecondProviderWhenFirstFails() async {
        let engine = makeEngine(
            primary: .failure(VoiceAssistantError.http(service: "Groq", status: 429, message: "limit")),
            fallback: .success(#"{"answer":"Fallback answer","category":"General Health","is_emergency":false,"action":""}"#)
        )
        engine.ask("Hello?")
        await waitUntilSettled(engine)
        #expect(engine.reply == "Fallback answer")
    }

    @Test func reportsFailureWhenAllProvidersFail() async {
        let engine = makeEngine(
            primary: .failure(VoiceAssistantError.emptyResponse("Groq")),
            fallback: .failure(VoiceAssistantError.emptyResponse("Gemini"))
        )
        engine.ask("Hello?")
        await waitUntilSettled(engine)
        #expect(engine.errorMessage != nil)
        #expect(engine.reply.isEmpty)
    }

    @Test func emergencyIsForcedEvenIfModelMissesIt() async {
        let engine = makeEngine(
            primary: .success(#"{"answer":"Try to rest.","category":"General Health","is_emergency":false,"action":""}"#),
            fallback: .failure(VoiceAssistantError.emptyResponse("Gemini"))
        )
        var captured: VoiceHealthInteraction?
        engine.onInteraction = { captured = $0 }

        engine.ask("I have chest pain and my left arm is numb")
        await waitUntilSettled(engine)

        #expect(captured?.isEmergencyWarning == true)
        #expect(captured?.category == "Emergency")
        #expect(engine.reply.contains("112"))
    }

    @Test func blankQuestionIsIgnored() {
        let engine = makeEngine(primary: .success("{}"), fallback: .success("{}"))
        engine.ask("   ")
        #expect(engine.state == .idle)
        #expect(engine.transcript.isEmpty)
    }
}
