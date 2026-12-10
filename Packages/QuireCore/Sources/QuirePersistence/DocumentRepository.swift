import Foundation
import QuireDomain

/// Local, file-based persistence for documents:
///   ~/Library/Application Support/Quire/Documents/index.json
///   ~/Library/Application Support/Quire/Documents/<uuid>.md
/// Pure I/O — no published state, no SwiftUI. `DocumentListViewModel` owns state.
public struct DocumentRepository: DocumentStoring, Sendable {
    private let paths: StoragePaths

    public var directory: URL { paths.directory }

    public static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Quire/Documents", isDirectory: true)
    }

    public init(directory: URL? = nil) {
        paths = StoragePaths(directory: directory ?? Self.defaultDirectory)
    }

    public func prepare() throws {
        try FileManager.default.createDirectory(at: paths.directory, withIntermediateDirectories: true)
    }

    public func loadIndex() throws -> [DocumentMeta] {
        guard FileManager.default.fileExists(atPath: paths.indexURL.path) else { return [] }
        let data = try Data(contentsOf: paths.indexURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([DocumentMeta].self, from: data)
    }

    public func saveIndex(_ documents: [DocumentMeta]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(documents).write(to: paths.indexURL, options: .atomic)
    }

    public func loadFolders() throws -> [Folder] {
        guard FileManager.default.fileExists(atPath: paths.foldersURL.path) else { return [] }
        let data = try Data(contentsOf: paths.foldersURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([Folder].self, from: data)
    }

    public func saveFolders(_ folders: [Folder]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(folders).write(to: paths.foldersURL, options: .atomic)
    }

    public func readBody(_ id: UUID) -> String {
        (try? String(contentsOf: paths.bodyURL(id), encoding: .utf8)) ?? ""
    }

    public func writeBody(_ id: UUID, _ text: String) throws {
        try Data(text.utf8).write(to: paths.bodyURL(id), options: .atomic)
    }

    /// macOS moves both files to the Trash (recoverable from Finder); other platforms have no
    /// user-visible trash for app files, so they are deleted.
    public func removeDocument(_ id: UUID) {
        for url in [paths.bodyURL(id), paths.conversationURL(id)] {
            #if os(macOS)
            try? FileManager.default.trashItem(at: url, resultingItemURL: nil)
            #else
            try? FileManager.default.removeItem(at: url)
            #endif
        }
    }
}
