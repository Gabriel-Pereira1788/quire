import Foundation

struct ChatMessage: Codable, Identifiable, Equatable {
    enum Role: String, Codable { case user, assistant }
    let id: UUID
    var role: Role
    var text: String
    var quote: String?
    var proposal: Proposal?
    var isDemo: Bool = false
    var date = Date()
}
