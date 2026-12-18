import Foundation

/// A document as the quire-api sends it (`GET /v1/documents`, `PUT` responses, 409 `current`).
public struct RemoteDocument: Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var body: String
    public var folderId: UUID?
    public var createdAt: Date
    public var updatedAt: Date
    public var version: Int
    public var deletedAt: Date?
    public var seq: Int
}

/// A folder as the quire-api sends it (`GET /v1/folders`).
public struct RemoteFolder: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var createdAt: Date
    public var updatedAt: Date
    public var version: Int
    public var deletedAt: Date?
    public var seq: Int
}

struct DocumentPage: Decodable { var documents: [RemoteDocument]; var cursor: Int; var hasMore: Bool }
struct FolderPage: Decodable { var folders: [RemoteFolder]; var cursor: Int; var hasMore: Bool }

struct SaveDocument: Encodable {
    var title: String
    var body: String
    var folderId: UUID?
    var createdAt: Date
    var updatedAt: Date
    var baseVersion: Int

    // `folderId: null` must be sent explicitly, so the root is a real value, not "unchanged".
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        try container.encode(body, forKey: .body)
        try container.encode(folderId, forKey: .folderId)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(baseVersion, forKey: .baseVersion)
    }

    private enum CodingKeys: String, CodingKey { case title, body, folderId, createdAt, updatedAt, baseVersion }
}

struct SaveFolder: Encodable {
    var name: String
    var createdAt: Date
    var updatedAt: Date
    var baseVersion: Int
}

/// The API speaks ISO 8601 with milliseconds (`2026-12-11T10:00:00.000Z`).
enum SyncDates {
    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(fractional.string(from: date))
        }
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            guard let date = fractional.date(from: text) ?? plain.date(from: text) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(text)"))
            }
            return date
        }
        return decoder
    }

    // ISO8601DateFormatter is thread-safe for formatting and parsing.
    nonisolated(unsafe) private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    nonisolated(unsafe) private static let plain = ISO8601DateFormatter()
}
