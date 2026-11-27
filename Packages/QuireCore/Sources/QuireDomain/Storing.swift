import Foundation

/// Where documents live. The app depends on this; the storage format is an implementation detail.
public protocol DocumentStoring {
    func prepare() throws
    func loadIndex() throws -> [DocumentMeta]
    func saveIndex(_ documents: [DocumentMeta]) throws
    func readBody(_ id: UUID) -> String
    func writeBody(_ id: UUID, _ text: String) throws
    /// Removes a document and its conversation. Recoverable where the platform allows it
    /// (the macOS Trash); permanent elsewhere.
    func removeDocument(_ id: UUID)
}

/// Where a document's assistant conversation lives. Callers address it by document ID only.
public protocol ConversationStoring {
    func load(for documentID: UUID) -> [ChatMessage]
    func save(_ messages: [ChatMessage], for documentID: UUID)
}
