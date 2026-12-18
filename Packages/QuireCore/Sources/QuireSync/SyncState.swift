import CryptoKit
import Foundation

/// What this device last agreed with the server about, persisted as `sync.json` beside the
/// documents. A local item whose fingerprint differs from the stored one changed here
/// since the last sync; a server item with a higher version changed elsewhere.
public struct SyncState: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public var version: Int
        public var fingerprint: String
    }

    public var documentsCursor = 0
    public var foldersCursor = 0
    public var documents: [UUID: Entry] = [:]
    public var folders: [UUID: Entry] = [:]
    /// Set once the pre-sync backup of the library exists.
    public var backedUp = false

    public init() {}

    static func fingerprint(_ parts: String...) -> String {
        let digest = SHA256.hash(data: Data(parts.joined(separator: "\u{1F}").utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

public protocol SyncStateStoring: Sendable {
    func load() -> SyncState
    func save(_ state: SyncState) throws
}

public struct FileSyncStateStore: SyncStateStoring {
    private let url: URL

    public init(directory: URL) {
        url = directory.appendingPathComponent("sync.json")
    }

    public func load() -> SyncState {
        guard let data = try? Data(contentsOf: url) else { return SyncState() }
        return (try? JSONDecoder().decode(SyncState.self, from: data)) ?? SyncState()
    }

    public func save(_ state: SyncState) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(state).write(to: url, options: .atomic)
    }
}
