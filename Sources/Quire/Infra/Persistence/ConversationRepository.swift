import Foundation
import QuireDomain

/// Reads and writes a document's assistant conversation (`<uuid>.chat.json`).
/// Pure I/O — `AssistantViewModel` owns the in-memory state.
struct ConversationRepository {
    func load(from url: URL) -> [ChatMessage] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ChatMessage].self, from: data)) ?? []
    }

    func save(_ messages: [ChatMessage], to url: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try? encoder.encode(messages).write(to: url, options: .atomic)
    }
}
