import Foundation

/// A proposed change to the document. Never applied without the author's approval.
public struct Proposal: Codable, Identifiable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable { case pending, applied, discarded }
    public let id: UUID
    public let action: String           // "improve"
    public let location: Int            // range in the document when proposed
    public let length: Int
    public let original: String
    public var revised: String
    public var notes: [String]
    public var intentRaw: String        // "improves" | "reorders"
    public var status: Status
    public var isDemo: Bool

    public init(id: UUID, action: String, location: Int, length: Int, original: String, revised: String,
                notes: [String], intentRaw: String, status: Status, isDemo: Bool) {
        self.id = id
        self.action = action
        self.location = location
        self.length = length
        self.original = original
        self.revised = revised
        self.notes = notes
        self.intentRaw = intentRaw
        self.status = status
        self.isDemo = isDemo
    }

    public var range: NSRange { NSRange(location: location, length: length) }
    public var intent: IntentKind {
        switch intentRaw {
        case "reorders": return .reorders
        case "newIdea": return .newIdea
        default: return .improves
        }
    }

    /// The assistant wrote this into the document, as opposed to improving a passage the author selected.
    public var isEdit: Bool { action == "edit" }
}

/// How a proposal relates to the author's original idea — drives the colored tag in review UI.
public enum IntentKind: Sendable {
    case improves, reorders, newIdea, question

    public var title: String {
        switch self {
        case .improves: return "Melhora a redação"
        case .reorders: return "Reorganiza sua ideia"
        case .newIdea: return "Introduz uma ideia nova"
        case .question: return "Pergunta para você"
        }
    }
}
