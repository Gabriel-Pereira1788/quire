import Foundation

/// Where documents live. The app depends on this; the storage format is an implementation detail.
public protocol DocumentStoring: Sendable {
    func prepare() throws
    func loadIndex() throws -> [DocumentMeta]
    func saveIndex(_ documents: [DocumentMeta]) throws
    func readBody(_ id: UUID) -> String
    func writeBody(_ id: UUID, _ text: String) throws
    /// Removes a document and its conversation. Recoverable where the platform allows it
    /// (the macOS Trash); permanent elsewhere.
    func removeDocument(_ id: UUID)
    /// A store with no saved folders yet (or an older index predating folders) yields `[]`.
    func loadFolders() throws -> [Folder]
    func saveFolders(_ folders: [Folder]) throws
}

/// Where a document's assistant conversation lives. Callers address it by document ID only.
public protocol ConversationStoring {
    /// A document with no saved conversation yields `[]`. An unreadable one throws.
    func load(for documentID: UUID) throws -> [ChatMessage]
    func save(_ messages: [ChatMessage], for documentID: UUID) throws
}

/// What went wrong in storage, in terms callers can act on (never raw `Foundation` errors).
public enum StorageError: Error, Equatable {
    /// The conversation file exists but could not be decoded. The original is kept beside it
    /// as `<name>.corrupt` so it is never silently overwritten.
    case corruptConversation
    case unreadable(String)
    case unwritable(String)
}
