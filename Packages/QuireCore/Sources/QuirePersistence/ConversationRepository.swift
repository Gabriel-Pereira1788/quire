import Foundation
import QuireDomain

/// Reads and writes a document's assistant conversation (`<uuid>.chat.json`).
/// Pure I/O — `AssistantViewModel` owns the in-memory state.
public struct ConversationRepository: ConversationStoring {
    private let paths: StoragePaths

    public init(directory: URL? = nil) {
        paths = StoragePaths(directory: directory ?? DocumentRepository.defaultDirectory)
    }

    public func load(for documentID: UUID) -> [ChatMessage] {
        guard let data = try? Data(contentsOf: paths.conversationURL(documentID)) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ChatMessage].self, from: data)) ?? []
    }

    public func save(_ messages: [ChatMessage], for documentID: UUID) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try? encoder.encode(messages).write(to: paths.conversationURL(documentID), options: .atomic)
    }
}
