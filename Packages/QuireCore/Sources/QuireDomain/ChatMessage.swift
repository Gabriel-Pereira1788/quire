import Foundation

public struct ChatMessage: Codable, Identifiable, Equatable, Sendable {
    public enum Role: String, Codable, Sendable { case user, assistant }
    public let id: UUID
    public var role: Role
    public var text: String
    public var quote: String?
    public var proposal: Proposal?
    public var isDemo: Bool
    public var date: Date

    public init(id: UUID, role: Role, text: String, quote: String? = nil, proposal: Proposal? = nil,
                isDemo: Bool = false, date: Date = Date()) {
        self.id = id
        self.role = role
        self.text = text
        self.quote = quote
        self.proposal = proposal
        self.isDemo = isDemo
        self.date = date
    }
}
