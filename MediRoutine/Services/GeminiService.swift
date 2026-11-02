import Foundation

/// Google AI Studio (Gemini): fallback for both speech-to-text and chat.
struct GeminiService: Transcribing, ChatCompleting {
    // gemini-2.5-flash is closed to new users; gemini-3.8-flash was verified live. Override with GEMINI_MODEL in Secrets.plist.
    static let defaultModel = "gemini-3.8-flash"

    private let session: URLSession
    private let apiKey: () -> String?
    private let model: () -> String
    private let baseURL: URL

    init(
        session: URLSession = .shared,
        baseURL: URL = URL(string: "https://generativelanguage.googleapis.com/v1beta")!,
        model: @escaping () -> String = { VoiceAPIKeys.value(for: "GEMINI_MODEL") ?? GeminiService.defaultModel },
        apiKey: @escaping () -> String? = { VoiceAPIKeys.gemini }
    ) {
        self.session = session
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
    }

    // MARK: Speech to text

    func transcribe(wavURL: URL) async throws -> String {
        let audio = try Data(contentsOf: wavURL).base64EncodedString()
        let payload: [String: Any] = [
            "contents": [[
                "parts": [
                    ["text": "Transcribe this audio exactly as spoken, in the original spoken language and script. Output only the transcript, nothing else."],
                    ["inline_data": ["mime_type": "audio/wav", "data": audio]]
                ]
            ]],
            "generationConfig": ["temperature": 0, "thinkingConfig": ["thinkingBudget": 0]]
        ]
        return try await generate(payload: payload, timeout: 45)
    }

    // MARK: Chat

    func complete(system: String, history: [ChatTurn], userText: String) async throws -> String {
        var contents: [[String: Any]] = history.map {
            ["role": $0.role == .user ? "user" : "model", "parts": [["text": $0.content]]]
        }
        contents.append(["role": "user", "parts": [["text": userText]]])

        let payload: [String: Any] = [
            "systemInstruction": ["parts": [["text": system]]],
            "contents": contents,
            "generationConfig": [
                "temperature": 0.3,
                "maxOutputTokens": 1024,
                "responseMimeType": "application/json",
                "thinkingConfig": ["thinkingBudget": 0]
            ]
        ]
        return try await generate(payload: payload, timeout: 30)
    }

    // MARK: Shared request

    private func generate(payload: [String: Any], timeout: TimeInterval) async throws -> String {
        guard let key = apiKey() else { throw VoiceAssistantError.missingAPIKey("Gemini") }

        // The key goes in a header (not the URL) so it never ends up in logs or error messages.
        var request = URLRequest(url: baseURL.appendingPathComponent("models/\(model()):generateContent"))
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let data = try await VoiceHTTP.send(request, service: "Gemini", session: session)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]]
        else { throw VoiceAssistantError.emptyResponse("Gemini") }

        let text = parts.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw VoiceAssistantError.emptyResponse("Gemini") }
        return text
    }
}
