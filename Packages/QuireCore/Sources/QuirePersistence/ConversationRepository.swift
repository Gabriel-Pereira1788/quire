import Foundation
import QuireDomain

/// Reads and writes a document's assistant conversation (`<uuid>.chat.json`).
/// Pure I/O — `AssistantViewModel` owns the in-memory state.
public struct ConversationRepository: ConversationStoring {
    private let paths: StoragePaths

    public init(directory: URL? = nil) {
        paths = StoragePaths(directory: directory ?? DocumentRepository.defaultDirectory)
    }

    public func load(for documentID: UUID) throws -> [ChatMessage] {
        let url = paths.conversationURL(documentID)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw StorageError.unreadable(error.localizedDescription) }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode([ChatMessage].self, from: data)
        } catch {
            keepCorruptCopy(of: url)
            throw StorageError.corruptConversation
        }
    }

    public func save(_ messages: [ChatMessage], for documentID: UUID) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            try encoder.encode(messages).write(to: paths.conversationURL(documentID), options: .atomic)
        } catch {
            throw StorageError.unwritable(error.localizedDescription)
        }
    }

    /// Best effort: if the copy fails the original is still untouched until the next save.
    private func keepCorruptCopy(of url: URL) {
        let backup = url.appendingPathExtension("corrupt")
        try? FileManager.default.removeItem(at: backup)
        try? FileManager.default.copyItem(at: url, to: backup)
    }
}
