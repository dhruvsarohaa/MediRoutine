import Foundation
import Observation

/// Orchestrates one voice conversation turn: record -> transcribe -> ask the model -> speak.
/// Groq is the primary provider; Gemini is the fallback; Apple Speech is the last-resort transcriber.
@MainActor
@Observable
final class VoiceAssistantEngine {
    enum State: Equatable {
        case idle
        case listening
        case transcribing
        case thinking
        case speaking
        case failed(String)
    }

    // MARK: Observable state

    private(set) var state: State = .idle
    /// Live text while listening, then the final transcript of the user's question.
    private(set) var transcript = ""
    /// The assistant's latest answer.
    private(set) var reply = ""
    private(set) var lastInteraction: VoiceHealthInteraction?

    var isListening: Bool { state == .listening }
    var isSpeaking: Bool { state == .speaking }
    var isBusy: Bool { state == .transcribing || state == .thinking }
    var errorMessage: String? {
        if case .failed(let message) = state { return message }
        return nil
    }

    // MARK: Configuration

    var language: AppLanguage = .english
    /// Optional summary of the user's medicines etc., added to the system prompt.
    var healthContext = ""
    var autoSpeakReplies = true
    /// Called after every completed question/answer pair (e.g. to add it to the history list).
    @ObservationIgnored var onInteraction: ((VoiceHealthInteraction) -> Void)?

    // MARK: Dependencies

    @ObservationIgnored private let speech: SpeechService
    @ObservationIgnored private let transcribers: [any Transcribing]
    @ObservationIgnored private let chatProviders: [any ChatCompleting]
    @ObservationIgnored private var history: [ChatTurn] = []
    @ObservationIgnored private var isStarting = false
    @ObservationIgnored private var turnTask: Task<Void, Never>?

    private static let maxHistoryTurns = 8

    init(
        speech: SpeechService? = nil,
        transcribers: [any Transcribing] = [GroqService(), GeminiService()],
        chatProviders: [any ChatCompleting] = [GroqService(), GeminiService()]
    ) {
        let speech = speech ?? SpeechService()
        self.speech = speech
        self.transcribers = transcribers
        self.chatProviders = chatProviders

        speech.onPartialTranscript = { [weak self] text in
            guard let self, self.state == .listening else { return }
            self.transcript = text
        }
        speech.onSilenceTimeout = { [weak self] in
            self?.finishListening()
        }
        speech.onSpeakingChanged = { [weak self] speaking in
            guard let self else { return }
            if speaking {
                if self.state != .listening { self.state = .speaking }
            } else if self.state == .speaking {
                self.state = .idle
            }
        }
    }

    // MARK: - Public controls

    /// Mic button behaviour: start listening, or stop and answer if already listening.
    func toggleListening() {
        switch state {
        case .listening:
            finishListening()
        case .speaking:
            stopSpeaking()
        case .idle, .failed:
            startListening()
        case .transcribing, .thinking:
            break
        }
    }

    func startListening() {
        guard !isStarting, state != .listening, !isBusy else { return }
        isStarting = true
        turnTask = Task {
            defer { isStarting = false }
            do {
                transcript = ""
                reply = ""
                try await speech.startRecording(language: language)
                state = .listening
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }

    /// Stops recording and runs the rest of the turn (transcribe, answer, speak).
    func finishListening() {
        guard state == .listening, let recording = speech.stopRecording() else { return }
        state = .transcribing
        turnTask = Task {
            defer { try? FileManager.default.removeItem(at: recording.wavURL) }
            guard recording.hadSpeech else {
                state = .failed(VoiceAssistantError.noSpeechDetected.localizedDescription)
                return
            }
            do {
                let question = try await transcribe(recording)
                transcript = question
                await answer(question)
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }

    /// Typed (or suggested-chip) question; same pipeline minus recording.
    func ask(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isBusy else { return }
        speech.stopSpeaking()
        transcript = question
        reply = ""
        turnTask = Task { await answer(question) }
    }

    func stopSpeaking() {
        speech.stopSpeaking()
        if state == .speaking { state = .idle }
    }

    /// Aborts whatever is in progress and returns to idle.
    func cancel() {
        turnTask?.cancel()
        turnTask = nil
        speech.stopSpeaking()
        Task { await speech.cancelRecording() }
        state = .idle
    }

    func clearConversation() {
        history.removeAll()
        transcript = ""
        reply = ""
    }

    // MARK: - Pipeline

    private func transcribe(_ recording: SpeechService.RecordingResult) async throws -> String {
        var lastError: Error?
        for provider in transcribers {
            do {
                let text = try await provider.transcribe(wavURL: recording.wavURL)
                if !text.isEmpty { return text }
            } catch {
                lastError = error
            }
        }
        // Whisper and Gemini both failed: fall back to what Apple Speech heard live.
        if !recording.appleTranscript.isEmpty { return recording.appleTranscript }
        throw VoiceAssistantError.allProvidersFailed(lastError?.localizedDescription ?? "")
    }

    private func answer(_ question: String) async {
        state = .thinking
        let system = VoicePrompt.system(language: language, healthContext: healthContext)

        var raw: String?
        var lastError: Error?
        for provider in chatProviders {
            do {
                raw = try await provider.complete(system: system, history: history, userText: question)
                break
            } catch {
                lastError = error
            }
        }
        guard !Task.isCancelled else { return }
        guard let raw else {
            state = .failed(VoiceAssistantError.allProvidersFailed(lastError?.localizedDescription ?? "").localizedDescription)
            return
        }

        var parsed = AssistantReply.parse(raw)
        // Safety net: never rely only on the model to flag an emergency.
        if EmergencyDetector.containsEmergency(question) || parsed.isEmergency {
            parsed.isEmergency = true
            parsed.category = "Emergency"
            if !parsed.answer.contains("112") {
                parsed.answer += " Please call 112 for emergency help."
            }
        }

        history.append(ChatTurn(role: .user, content: question))
        history.append(ChatTurn(role: .assistant, content: parsed.answer))
        if history.count > Self.maxHistoryTurns * 2 {
            history.removeFirst(history.count - Self.maxHistoryTurns * 2)
        }

        let interaction = VoiceHealthInteraction(
            userQuestion: question,
            spokenAnswer: parsed.answer,
            category: parsed.category,
            isEmergencyWarning: parsed.isEmergency,
            actionSuggestion: parsed.actionSuggestion
        )
        reply = parsed.answer
        lastInteraction = interaction
        onInteraction?(interaction)

        if autoSpeakReplies {
            state = .speaking
            speech.speak(parsed.answer, languageCode: speechLanguageCode(for: parsed))
        } else {
            state = .idle
        }
    }

    /// Use the language the model replied in, if it is one we support; otherwise the app language.
    private func speechLanguageCode(for reply: AssistantReply) -> String {
        if let code = reply.languageCode, AppLanguage.allCases.contains(where: { $0.code == code }) {
            return code
        }
        return language.code
    }
}
