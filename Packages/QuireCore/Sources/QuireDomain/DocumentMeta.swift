import Foundation

/// Metadata for one document. The body lives in `<id>.md` as plain Markdown.
public struct DocumentMeta: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var created: Date
    public var modified: Date
    public var snippet: String

    public init(id: UUID, title: String, created: Date, modified: Date, snippet: String) {
        self.id = id
        self.title = title
        self.created = created
        self.modified = modified
        self.snippet = snippet
    }
}

public enum SaveState: Equatable, Sendable {
    case saved, saving, failed(String)
}
