import Foundation
import QuireDomain

/// Online adapter: OpenRouter's chat completions API (OpenAI-compatible request/response
/// shape, routes to whichever underlying model you configure — including its own
/// `openrouter/auto` router). https://openrouter.ai/docs/api_reference/overview
public struct OpenRouterProvider: AIProvider {
    private let apiKey: String
    private let model: String
    private let session: URLSession

    public init(apiKey: String, model: String, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
    }

    public var isDemo: Bool { false }
    public var displayName: String { model }

    public func complete(system: String, messages: [AIMessage]) async throws -> String {
        var req = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/chat/completions")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 90
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "authorization")
        // Recommended by OpenRouter for usage attribution; harmless if ignored.
        req.setValue("Quire", forHTTPHeaderField: "x-title")
        var chatMessages: [[String: String]] = [["role": "system", "content": system]]
        chatMessages += messages.map { ["role": $0.role.rawValue, "content": $0.content] }
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1500,
            "messages": chatMessages
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response): (Data, URLResponse)
        do { (data, response) = try await session.data(for: req) }
        catch { throw AIError.transport(error.localizedDescription) }

        guard let http = response as? HTTPURLResponse else { throw AIError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { ($0?["error"] as? [String: Any])?["message"] as? String }
            throw AIError.http(http.statusCode, message ?? String(data: data, encoding: .utf8) ?? "")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let text = (choices.first?["message"] as? [String: Any])?["content"] as? String,
              !text.isEmpty else { throw AIError.badResponse }
        return text
    }
}
