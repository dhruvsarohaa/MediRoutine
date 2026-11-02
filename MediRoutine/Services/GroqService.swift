import Foundation

/// Groq: Whisper speech-to-text and Llama chat completions (OpenAI-compatible API).
struct GroqService: Transcribing, ChatCompleting {
    static let whisperModel = "whisper-large-v3-turbo"
    // llama-3.3-70b is no longer served to this account; gpt-oss-120b was verified live (JSON mode, Hindi).
    static let chatModel = "openai/gpt-oss-120b"

    private let session: URLSession
    private let apiKey: () -> String?
    private let baseURL: URL

    init(
        session: URLSession = .shared,
        baseURL: URL = URL(string: "https://api.groq.com/openai/v1")!,
        apiKey: @escaping () -> String? = { VoiceAPIKeys.groq }
    ) {
        self.session = session
        self.baseURL = baseURL
        self.apiKey = apiKey
    }

    // MARK: Speech to text

    func transcribe(wavURL: URL) async throws -> String {
        guard let key = apiKey() else { throw VoiceAssistantError.missingAPIKey("Groq") }

        let boundary = "Boundary-\(UUID().uuidString)"
        var body = Data()
        func appendField(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n")
        }
        appendField("model", Self.whisperModel)
        appendField("response_format", "json")
        appendField("temperature", "0")
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"audio.wav\"\r\nContent-Type: audio/wav\r\n\r\n")
        body.append(try Data(contentsOf: wavURL))
        body.append("\r\n--\(boundary)--\r\n")

        var request = URLRequest(url: baseURL.appendingPathComponent("audio/transcriptions"))
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let data = try await VoiceHTTP.send(request, service: "Groq", session: session)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let text = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty
        else { throw VoiceAssistantError.emptyResponse("Groq") }
        return text
    }

    // MARK: Chat

    func complete(system: String, history: [ChatTurn], userText: String) async throws -> String {
        guard let key = apiKey() else { throw VoiceAssistantError.missingAPIKey("Groq") }

        var messages: [[String: String]] = [["role": "system", "content": system]]
        messages += history.map { ["role": $0.role.rawValue, "content": $0.content] }
        messages.append(["role": "user", "content": userText])

        let payload: [String: Any] = [
            "model": Self.chatModel,
            "messages": messages,
            "temperature": 0.3,
            // gpt-oss is a reasoning model: reasoning tokens count toward the limit, so leave headroom.
            "max_tokens": 1200,
            "reasoning_effort": "low",
            "response_format": ["type": "json_object"]
        ]

        var request = URLRequest(url: baseURL.appendingPathComponent("chat/completions"))
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let data = try await VoiceHTTP.send(request, service: "Groq", session: session)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = (message["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !content.isEmpty
        else { throw VoiceAssistantError.emptyResponse("Groq") }
        return content
    }
}

extension Data {
    fileprivate mutating func append(_ string: String) {
        append(Data(string.utf8))
    }
}
