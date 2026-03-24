import Foundation

enum GroqError: LocalizedError {
    case invalidAPIKey
    case rateLimited
    case networkError(Error)
    case emptyResponse
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey: return "Invalid API key"
        case .rateLimited: return "Rate limit exceeded, try again"
        case .networkError(let err): return "Network error: \(err.localizedDescription)"
        case .emptyResponse: return "Empty response from API"
        case .invalidResponse(let msg): return "Invalid response: \(msg)"
        }
    }
}

class GroqService {
    private let apiKey: String
    private let baseURL = "https://api.groq.com/openai/v1"

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func transcribe(audioURL: URL, language: String) async throws -> String {
        let url = URL(string: "\(baseURL)/audio/transcriptions")!
        let boundary = "Boundary-\(UUID().uuidString)"

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let audioData = try Data(contentsOf: audioURL)
        var body = Data()

        // file field
        body.appendMultipart(boundary: boundary, name: "file", filename: "audio.wav", mimeType: "audio/wav", data: audioData)
        // model field
        body.appendMultipart(boundary: boundary, name: "model", value: "whisper-large-v3-turbo")
        // language field
        body.appendMultipart(boundary: boundary, name: "language", value: language)
        // response_format field
        body.appendMultipart(boundary: boundary, name: "response_format", value: "text")
        // temperature field
        body.appendMultipart(boundary: boundary, name: "temperature", value: "0")
        // close
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        try checkHTTPResponse(response)

        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if text.isEmpty || Self.isHallucination(text) {
            throw GroqError.emptyResponse
        }
        return text
    }

    /// Whisper hallucinates these phrases on silence or near-silence
    private static let hallucinations: Set<String> = [
        "продолжение следует",
        "продолжение следует.",
        "продолжение следует...",
        "субтитры",
        "субтитры.",
        "субтитры сделал dyadyasasha",
        "редактор субтитров а.семкин",
        "thank you",
        "thank you.",
        "thanks for watching",
        "thanks for watching!",
        "thanks for watching.",
        "you",
        "...",
        ".",
    ]

    private static func isHallucination(_ text: String) -> Bool {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return hallucinations.contains(normalized)
    }

    func cleanupTranscript(_ rawText: String) async throws -> String {
        let url = URL(string: "\(baseURL)/chat/completions")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "model": "llama-3.1-8b-instant",
            "temperature": 0.3,
            "max_tokens": 1024,
            "messages": [
                [
                    "role": "system",
                    "content": "You are a transcription cleanup assistant. You receive raw speech-to-text output in Russian and clean it up. Rules: remove filler words (эм, ммм, ну, вот, это, короче, типа, как бы), remove false starts and self-corrections, remove repeated words/phrases, fix obvious punctuation. Preserve the original meaning, tone, and language (Russian). Output ONLY the cleaned text, nothing else, no explanations."
                ],
                [
                    "role": "user",
                    "content": rawText
                ]
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        try checkHTTPResponse(response)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let first = choices.first,
              let message = first["message"] as? [String: Any],
              let content = message["content"] as? String else {
            return rawText // fallback to raw
        }

        let cleaned = content.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? rawText : cleaned
    }

    private func checkHTTPResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { return }
        switch http.statusCode {
        case 200...299: return
        case 401: throw GroqError.invalidAPIKey
        case 429: throw GroqError.rateLimited
        default: throw GroqError.invalidResponse("HTTP \(http.statusCode)")
        }
    }
}

private extension Data {
    mutating func appendMultipart(boundary: String, name: String, filename: String, mimeType: String, data: Data) {
        append("--\(boundary)\r\n".data(using: .utf8)!)
        append("Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        append(data)
        append("\r\n".data(using: .utf8)!)
    }

    mutating func appendMultipart(boundary: String, name: String, value: String) {
        append("--\(boundary)\r\n".data(using: .utf8)!)
        append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
        append("\(value)\r\n".data(using: .utf8)!)
    }
}
