import Foundation

// MARK: - Errors

enum VoiceAssistantError: LocalizedError, Equatable {
    case missingAPIKey(String)
    case http(service: String, status: Int, message: String)
    case network(service: String, message: String)
    case emptyResponse(String)
    case noSpeechDetected
    case permissionDenied(String)
    case audioFailure(String)
    case allProvidersFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey(let service):
            return "\(service) API key is missing. Add it to Secrets.plist."
        case .http(let service, let status, let message):
            return "\(service) returned an error (\(status)): \(message)"
        case .network(let service, let message):
            return "Could not reach \(service): \(message)"
        case .emptyResponse(let service):
            return "\(service) returned an empty response."
        case .noSpeechDetected:
            return "I didn't hear anything. Please try again."
        case .permissionDenied(let what):
            return "\(what) permission is required. Enable it in Settings > MediRoutine."
        case .audioFailure(let message):
            return "Audio problem: \(message)"
        case .allProvidersFailed(let message):
            return "The assistant is unavailable right now. \(message)"
        }
    }
}

// MARK: - API Keys (read from the git-ignored Secrets.plist bundled with the app)

enum VoiceAPIKeys {
    private static let values: [String: Any] = {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return [:] }
        return plist
    }()

    /// Returns nil for missing, empty, or placeholder ("YOUR_...") values.
    static func value(for key: String) -> String? {
        guard let raw = values[key] as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("YOUR_") else { return nil }
        return trimmed
    }

    static var groq: String? { value(for: "GROQ_API_KEY") }
    static var gemini: String? { value(for: "GEMINI_API_KEY") }
}

// MARK: - Service Protocols

struct ChatTurn: Equatable {
    enum Role: String { case user, assistant }
    let role: Role
    let content: String
}

protocol Transcribing {
    /// Transcribes a 16 kHz mono WAV file.
    func transcribe(wavURL: URL) async throws -> String
}

protocol ChatCompleting {
    /// Returns the raw model output (expected to be a JSON object, see `AssistantReply.parse`).
    func complete(system: String, history: [ChatTurn], userText: String) async throws -> String
}

// MARK: - Shared HTTP helper

enum VoiceHTTP {
    static func send(_ request: URLRequest, service: String, session: URLSession) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw VoiceAssistantError.network(service: service, message: error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw VoiceAssistantError.emptyResponse(service)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw VoiceAssistantError.http(service: service, status: http.statusCode, message: errorMessage(from: data))
        }
        return data
    }

    /// Both Groq and Gemini use `{"error": {"message": "..."}}`.
    static func errorMessage(from data: Data) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? [String: Any],
           let message = error["message"] as? String {
            return message
        }
        return String(String(decoding: data, as: UTF8.self).prefix(200))
    }
}

// MARK: - Assistant Reply

struct AssistantReply: Equatable {
    var answer: String
    var category: String
    var isEmergency: Bool
    var actionSuggestion: String?
    var languageCode: String?

    static let categories = [
        "Drug Interaction", "Missed Dose", "Diet", "Side Effects",
        "Cost Saving", "Insurance", "General Health", "Emergency"
    ]

    private struct Payload: Decodable {
        let answer: String?
        let category: String?
        let isEmergency: Bool?
        let action: String?
        let languageCode: String?

        enum CodingKeys: String, CodingKey {
            case answer, category, action
            case isEmergency = "is_emergency"
            case languageCode = "language_code"
        }
    }

    /// Parses the model's JSON output. Falls back to treating the whole text as the answer.
    static func parse(_ raw: String) -> AssistantReply {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end {
            text = String(text[start...end])
        }
        if let data = text.data(using: .utf8),
           let payload = try? JSONDecoder().decode(Payload.self, from: data),
           let answer = payload.answer?.trimmingCharacters(in: .whitespacesAndNewlines),
           !answer.isEmpty {
            let action = payload.action?.trimmingCharacters(in: .whitespacesAndNewlines)
            let category = payload.category.flatMap { categories.contains($0) ? $0 : nil } ?? "General Health"
            return AssistantReply(
                answer: stripMarkdown(answer),
                category: category,
                isEmergency: payload.isEmergency ?? false,
                actionSuggestion: (action?.isEmpty ?? true) ? nil : stripMarkdown(action ?? ""),
                languageCode: payload.languageCode
            )
        }
        return AssistantReply(
            answer: stripMarkdown(raw.trimmingCharacters(in: .whitespacesAndNewlines)),
            category: "General Health",
            isEmergency: false,
            actionSuggestion: nil,
            languageCode: nil
        )
    }

    /// Text is shown and read aloud, so remove markdown symbols the model may add anyway.
    static func stripMarkdown(_ text: String) -> String {
        text.replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "__", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "* ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Prompt

enum VoicePrompt {
    static func system(language: AppLanguage, healthContext: String) -> String {
        let languageCodes = AppLanguage.allCases.map(\.code).joined(separator: ", ")
        var prompt = """
        You are MediRoutine Voice AI, a friendly health companion inside a medicine-reminder app for people in India.
        Your answers are read aloud, so keep them short (2 to 4 sentences), warm, and in plain spoken language.

        Rules:
        - Reply in the same language the user spoke. If unclear, reply in the app language: \(language.code).
        - Plain text only. No markdown, bullet points, emojis, or symbols.
        - You give general health information only. Never diagnose, never prescribe, and never give or change medicine doses. For dose or treatment decisions, tell the user to ask their doctor or pharmacist.
        - If the user describes a possible emergency (chest pain, trouble breathing, stroke signs, fainting, heavy bleeding, overdose, thoughts of self-harm), set is_emergency to true and tell them to call 112 or go to the nearest hospital immediately.
        - If you are not sure, say so and suggest consulting a doctor.

        Respond with ONLY a JSON object, no other text, in exactly this shape:
        {"answer": "<spoken answer>", "category": "<one of: \(AssistantReply.categories.joined(separator: ", "))>", "is_emergency": <true or false>, "action": "<one short next step, or empty string>", "language_code": "<language of your answer, one of: \(languageCodes)>"}
        """
        let context = healthContext.trimmingCharacters(in: .whitespacesAndNewlines)
        if !context.isEmpty {
            prompt += "\n\nUser's health context (use only when relevant):\n\(context)"
        }
        return prompt
    }
}

// MARK: - Emergency Detection (deterministic safety net, independent of the LLM)

enum EmergencyDetector {
    private static let phrases = [
        "chest pain", "heart attack", "can't breathe", "cannot breathe", "trouble breathing",
        "difficulty breathing", "shortness of breath", "unconscious", "fainted", "stroke",
        "heavy bleeding", "bleeding heavily", "overdose", "suicide", "kill myself", "seizure",
        "सीने में दर्द", "सांस नहीं", "साँस नहीं", "बेहोश", "दिल का दौरा", "आत्महत्या", "खून बह"
    ]

    static func containsEmergency(_ text: String) -> Bool {
        let lower = text.lowercased()
        return phrases.contains { lower.contains($0) }
    }
}
