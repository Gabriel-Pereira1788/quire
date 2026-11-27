import Foundation

/// A proposed change to the document. Never applied without the author's approval.
struct Proposal: Codable, Identifiable, Equatable {
    enum Status: String, Codable { case pending, applied, discarded }
    let id: UUID
    let action: String           // "improve"
    let location: Int            // range in the document when proposed
    let length: Int
    let original: String
    var revised: String
    var notes: [String]
    var intentRaw: String        // "improves" | "reorders"
    var status: Status
    var isDemo: Bool

    var range: NSRange { NSRange(location: location, length: length) }
    var intent: IntentKind { intentRaw == "reorders" ? .reorders : .improves }
}

/// How a proposal relates to the author's original idea — drives the colored tag in review UI.
enum IntentKind {
    case improves, reorders, newIdea, question

    var title: String {
        switch self {
        case .improves: return "Improves wording"
        case .reorders: return "Reorders your idea"
        case .newIdea: return "Introduces a new idea"
        case .question: return "Question for you"
        }
    }
}
