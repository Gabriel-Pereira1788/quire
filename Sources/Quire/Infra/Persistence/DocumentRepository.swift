import Foundation
import QuireDomain

/// Local, file-based persistence for documents and their conversations:
///   ~/Library/Application Support/Quire/Documents/index.json
///   ~/Library/Application Support/Quire/Documents/<uuid>.md
///   ~/Library/Application Support/Quire/Documents/<uuid>.chat.json
/// Pure I/O — no published state, no SwiftUI. `DocumentListViewModel` owns state.
struct DocumentRepository {
    let directory: URL

    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.directory = base.appendingPathComponent("Quire/Documents", isDirectory: true)
        }
    }

    func prepare() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func loadIndex() throws -> [DocumentMeta] {
        guard FileManager.default.fileExists(atPath: indexURL.path) else { return [] }
        let data = try Data(contentsOf: indexURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([DocumentMeta].self, from: data)
    }

    func saveIndex(_ documents: [DocumentMeta]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(documents).write(to: indexURL, options: .atomic)
    }

    func readBody(_ id: UUID) -> String {
        (try? String(contentsOf: fileURL(id), encoding: .utf8)) ?? ""
    }

    func writeBody(_ id: UUID, _ text: String) throws {
        try Data(text.utf8).write(to: fileURL(id), options: .atomic)
    }

    /// Moves to the Trash rather than unlinking — recoverable from Finder.
    func trash(_ id: UUID) {
        try? FileManager.default.trashItem(at: fileURL(id), resultingItemURL: nil)
        try? FileManager.default.trashItem(at: conversationURL(id), resultingItemURL: nil)
    }

    func conversationURL(_ id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).chat.json")
    }

    func fileURL(_ id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).md")
    }

    private var indexURL: URL { directory.appendingPathComponent("index.json") }
}
