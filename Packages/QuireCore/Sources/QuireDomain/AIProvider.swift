import Foundation

public struct AIMessage: Codable, Equatable, Sendable {
    public enum Role: String, Codable, Sendable { case user, assistant }
    public var role: Role
    public var content: String

    public init(role: Role, content: String) {
        self.role = role
        self.content = content
    }
}

public enum AIError: LocalizedError {
    case notConfigured
    case http(Int, String)
    case badResponse
    case emptyReply(String)
    case transport(String)
    /// The provider can't be reached right now (the Mac is off, no network). The only error
    /// after which another provider may answer instead.
    case unavailable(String)
    /// The provider was reached and refused, with its own explanation (e.g. a plan limit).
    case remote(String)

    public var errorDescription: String? {
        switch self {
        case .notConfigured: return "Nenhum provedor de IA está configurado."
        case .http(let code, let body): return "O provedor respondeu \(code). \(body.prefix(160))"
        case .badResponse: return "Não foi possível ler a resposta do provedor."
        case .emptyReply: return "O provedor devolveu uma resposta vazia."
        case .transport(let msg): return msg
        case .unavailable(let msg): return msg
        case .remote(let msg): return msg
        }
    }
}

/// The single integration boundary for AI. Everything above this
/// (prompts, conversation state, UI) is adapter-agnostic — swap the
/// implementation (online, on-device, demo) without touching a module.
public protocol AIProvider: Sendable {
    var isDemo: Bool { get }
    var displayName: String { get }
    func complete(system: String, messages: [AIMessage]) async throws -> String
}
