import Foundation

struct AIMessage: Codable, Equatable {
    enum Role: String, Codable { case user, assistant }
    var role: Role
    var content: String
}

enum AIError: LocalizedError {
    case notConfigured
    case http(Int, String)
    case badResponse
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "No AI provider is configured."
        case .http(let code, let body): return "The provider returned \(code). \(body.prefix(160))"
        case .badResponse: return "The provider’s response couldn’t be read."
        case .transport(let msg): return msg
        }
    }
}

/// The single integration boundary for AI. Everything above this
/// (prompts, conversation state, UI) is adapter-agnostic — swap the
/// implementation (online, on-device, demo) without touching a module.
protocol AIProvider: Sendable {
    var isDemo: Bool { get }
    var displayName: String { get }
    func complete(system: String, messages: [AIMessage]) async throws -> String
}
