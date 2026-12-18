import Foundation

/// How much of the provider's budget is left, when the provider reports it (today only
/// Claude Code does — it streams the subscription's rate-limit windows with each reply).
public struct AIUsage: Codable, Equatable, Sendable {
    /// Share of the plan's current 5-hour session already spent, 0–100.
    public var sessionUsedPercent: Double?
    public var sessionResetsAt: Date?
    /// Share of the plan's 7-day limit already spent, 0–100.
    public var weeklyUsedPercent: Double?
    /// Share of the model's context window the last request filled, 0–100.
    public var contextUsedPercent: Double?
    public var model: String?

    public init(sessionUsedPercent: Double? = nil, sessionResetsAt: Date? = nil, weeklyUsedPercent: Double? = nil,
                contextUsedPercent: Double? = nil, model: String? = nil) {
        self.sessionUsedPercent = sessionUsedPercent
        self.sessionResetsAt = sessionResetsAt
        self.weeklyUsedPercent = weeklyUsedPercent
        self.contextUsedPercent = contextUsedPercent
        self.model = model
    }

    /// What the ring shows: what's left of the plan's session, or — when the provider
    /// doesn't report plan limits — what's left of the context window.
    public var remainingPercent: Double? {
        guard let used = sessionUsedPercent ?? contextUsedPercent else { return nil }
        return min(max(100 - used, 0), 100)
    }

    public var isSessionLimit: Bool { sessionUsedPercent != nil }
}

/// A provider that can say how much budget a reply cost. Optional on purpose: most
/// providers can't, and the assistant simply shows no ring for them.
public protocol AIUsageReporting: AIProvider {
    func completeReportingUsage(system: String, messages: [AIMessage]) async throws -> (reply: String, usage: AIUsage?)
}
