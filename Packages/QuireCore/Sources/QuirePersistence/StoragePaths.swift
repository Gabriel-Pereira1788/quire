import Foundation

/// Single source of truth for where files live, shared by both repositories:
///   <directory>/index.json
///   <directory>/folders.json
///   <directory>/<uuid>.md
///   <directory>/<uuid>.chat.json
struct StoragePaths {
    let directory: URL

    var indexURL: URL { directory.appendingPathComponent("index.json") }
    var foldersURL: URL { directory.appendingPathComponent("folders.json") }

    func bodyURL(_ id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).md")
    }

    func conversationURL(_ id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).chat.json")
    }
}
