import Foundation

/// Metadata for one document. The body lives in `<id>.md` as plain Markdown.
public struct DocumentMeta: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var created: Date
    public var modified: Date
    public var snippet: String
    /// `nil` means "no folder" (shown at the root). Optional, so documents saved before
    /// folders existed decode this as `nil` automatically — no migration needed.
    public var folderID: UUID?

    public init(id: UUID, title: String, created: Date, modified: Date, snippet: String, folderID: UUID? = nil) {
        self.id = id
        self.title = title
        self.created = created
        self.modified = modified
        self.snippet = snippet
        self.folderID = folderID
    }
}

public enum SaveState: Equatable, Sendable {
    case saved, saving, failed(String)
}
