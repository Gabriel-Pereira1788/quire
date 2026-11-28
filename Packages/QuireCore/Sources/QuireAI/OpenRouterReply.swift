// Reads the text out of an OpenRouter chat reply, tolerating the shapes it really sends:
// an error object inside a 200, content as a list of parts, or an empty answer with a reason.

import Foundation
import QuireDomain

enum OpenRouterReply {
    static func text(from data: Data) throws -> String {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw AIError.badResponse }
        if let error = json["error"] as? [String: Any] {
            throw AIError.http(error["code"] as? Int ?? 502, error["message"] as? String ?? "")
        }
        guard let choice = (json["choices"] as? [[String: Any]])?.first else { throw AIError.badResponse }
        if let error = choice["error"] as? [String: Any] {
            throw AIError.http(error["code"] as? Int ?? 502, error["message"] as? String ?? "")
        }
        let message = choice["message"] as? [String: Any]
        let text = content(message?["content"]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw AIError.emptyReply(choice["finish_reason"] as? String ?? "") }
        return text
    }

    private static func content(_ value: Any?) -> String {
        if let string = value as? String { return string }
        let parts = value as? [[String: Any]] ?? []
        return parts.compactMap { $0["text"] as? String }.joined()
    }
}
