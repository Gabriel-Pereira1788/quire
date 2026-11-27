import Foundation
import FoundationModels
import QuireDomain

/// On-device adapter: Apple Intelligence's Foundation Models framework.
///
/// Stateless per the `AIProvider` contract — each call opens a fresh
/// `LanguageModelSession` and replays the conversation as a single instructed
/// prompt, the same way `OpenRouterProvider` resends full history on every request.
public struct FoundationModelsProvider: AIProvider {
    public init() {}

    public var isDemo: Bool { false }
    public var displayName: String { "On-device (Apple Intelligence)" }

    /// Hardware, OS setting and region all gate this — check before every session.
    public static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    public func complete(system: String, messages: [AIMessage]) async throws -> String {
        guard Self.isAvailable else { throw AIError.notConfigured }
        let session = LanguageModelSession(instructions: system)
        let prompt = messages
            .map { ($0.role == .user ? "User: " : "Assistant: ") + $0.content }
            .joined(separator: "\n\n")
        do {
            let response = try await session.respond(to: prompt)
            return response.content
        } catch {
            throw AIError.transport(error.localizedDescription)
        }
    }
}
