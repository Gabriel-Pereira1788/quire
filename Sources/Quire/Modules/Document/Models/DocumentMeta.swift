import Foundation

/// Metadata for one document. The body lives in `<id>.md` as plain Markdown.
struct DocumentMeta: Codable, Identifiable, Hashable {
    let id: UUID
    var title: String
    var created: Date
    var modified: Date
    var snippet: String
}

enum SaveState: Equatable {
    case saved, saving, failed(String)
}
