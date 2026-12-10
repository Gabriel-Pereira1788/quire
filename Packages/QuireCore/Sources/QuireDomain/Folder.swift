import Foundation

/// A named, flat collection of documents. Folders don't nest — a document belongs to at
/// most one folder (`DocumentMeta.folderID`), or none (shown at the root).
public struct Folder: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var created: Date

    public init(id: UUID, name: String, created: Date) {
        self.id = id
        self.name = name
        self.created = created
    }
}
