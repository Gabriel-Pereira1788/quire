import Foundation
import QuireDomain

/// Reads the newline-delimited JSON that `claude -p --output-format stream-json --verbose`
/// prints, keeping only what the assistant needs: the reply, whether it failed, and usage.
/// Pure and line-at-a-time, so it is tested without running `claude`.
struct ClaudeCodeStream {
    private(set) var reply: String?
    private(set) var errorMessage: String?
    private(set) var usage = AIUsage()
    private var lastRequestTokens: Double?
    private var mainModel: String?

    mutating func consume(_ line: String) {
        guard let data = line.data(using: .utf8),
              let event = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        switch event["type"] as? String {
        case "system":
            if let model = event["model"] as? String { mainModel = model }
        case "assistant":
            readAssistant(event["message"] as? [String: Any])
        case "rate_limit_event":
            readRateLimits(event["rate_limit_info"] as? [String: Any])
        case "result":
            readResult(event)
        default:
            break
        }
    }

    /// `nil` when the stream carried no usage at all.
    var reportedUsage: AIUsage? { usage == AIUsage() ? nil : usage }

    // MARK: Events

    private mutating func readAssistant(_ message: [String: Any]?) {
        guard let message else { return }
        if let model = message["model"] as? String { mainModel = model }
        guard let tokens = message["usage"] as? [String: Any] else { return }
        let keys = ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens"]
        lastRequestTokens = keys.compactMap { Self.number(tokens[$0]) }.reduce(0, +)
    }

    private mutating func readRateLimits(_ info: [String: Any]?) {
        guard let info else { return }
        let windows = info["unifiedWindows"] as? [String: Any] ?? [:]
        if let session = windows["five_hour"] as? [String: Any] {
            usage.sessionUsedPercent = Self.percent(session["utilization"])
            usage.sessionResetsAt = Self.date(session["resetsAt"])
        } else if info["rateLimitType"] as? String == "five_hour" {
            usage.sessionUsedPercent = Self.percent(info["utilization"])
            usage.sessionResetsAt = Self.date(info["resetsAt"])
        }
        if let week = windows["seven_day"] as? [String: Any] {
            usage.weeklyUsedPercent = Self.percent(week["utilization"])
        }
    }

    private mutating func readResult(_ event: [String: Any]) {
        let text = event["result"] as? String
        if event["is_error"] as? Bool == true {
            errorMessage = text ?? (event["api_error"] as? String) ?? "erro desconhecido"
        } else {
            reply = text
        }
        guard let models = event["modelUsage"] as? [String: Any] else { return }
        let model = mainModel.flatMap { models[$0] as? [String: Any] } ?? models.values.first as? [String: Any]
        usage.model = mainModel
        if let window = Self.number(model?["contextWindow"]), window > 0, let used = lastRequestTokens {
            usage.contextUsedPercent = min(used / window * 100, 100)
        }
    }

    // MARK: Values

    private static func number(_ value: Any?) -> Double? {
        (value as? NSNumber)?.doubleValue ?? (value as? String).flatMap(Double.init)
    }

    /// Utilization arrives as a 0–1 fraction.
    private static func percent(_ value: Any?) -> Double? {
        number(value).map { $0 <= 1 ? $0 * 100 : $0 }
    }

    private static func date(_ value: Any?) -> Date? {
        number(value).map { Date(timeIntervalSince1970: $0 > 10_000_000_000 ? $0 / 1000 : $0) }
    }
}
