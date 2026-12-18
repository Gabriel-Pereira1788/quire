import Foundation
import QuireDomain

/// Asks `primary` and, only when it can't be reached (`AIError.unavailable`), `fallback`.
/// Any other error — a refusal, a bad reply — is the answer and goes to the author as is.
public struct FallbackProvider: AIUsageReporting {
    public let primary: AIProvider
    public let fallback: AIProvider

    public init(primary: AIProvider, fallback: AIProvider) {
        self.primary = primary
        self.fallback = fallback
    }

    public var isDemo: Bool { primary.isDemo }
    public var displayName: String { primary.displayName }

    public func complete(system: String, messages: [AIMessage]) async throws -> String {
        try await completeReportingUsage(system: system, messages: messages).reply
    }

    public func completeReportingUsage(system: String, messages: [AIMessage]) async throws -> (reply: String, usage: AIUsage?) {
        do {
            return try await Self.ask(primary, system: system, messages: messages)
        } catch AIError.unavailable {
            return try await Self.ask(fallback, system: system, messages: messages)
        }
    }

    private static func ask(_ provider: AIProvider, system: String, messages: [AIMessage]) async throws -> (reply: String, usage: AIUsage?) {
        if let reporting = provider as? AIUsageReporting {
            return try await reporting.completeReportingUsage(system: system, messages: messages)
        }
        return (try await provider.complete(system: system, messages: messages), nil)
    }
}
