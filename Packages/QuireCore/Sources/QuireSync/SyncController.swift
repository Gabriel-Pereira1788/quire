import Combine
import Foundation
import QuireDocuments

/// What both apps talk to: the on/off switch (persisted), the server baked into the build,
/// the current status, and when to sync — at launch, on returning to the app, a few seconds after
/// edits, and every minute. Builds and replaces the `SyncEngine` as settings change.
@MainActor
public final class SyncController: ObservableObject {
    @Published public var enabled: Bool {
        didSet { defaults.set(enabled, forKey: Keys.enabled) }
    }
    /// Where quire-api lives. Not a setting: it ships in the build (see `bundledServerURL`).
    public let serverURL: String
    @Published public private(set) var status: SyncEngine.Status = .off("A sincronização está desligada.")

    public nonisolated static let defaultServerURL = "http://localhost:3000/"
    /// Info.plist key filled from the `QUIRE_SYNC_SERVER_URL` build setting.
    public nonisolated static let serverURLInfoKey = "QuireSyncServerURL"

    private let library: DocumentListViewModel
    private let directory: URL
    private let deviceName: String
    private let defaults: UserDefaults
    private let makeKeys: () -> any AccountKeyProviding
    private var engine: SyncEngine?
    private var bag = Set<AnyCancellable>()
    private var editsDebounce: AnyCancellable?

    private enum Keys {
        static let enabled = "sync.enabled"
        /// Earlier builds let the author type the address; dropped so the build's wins.
        static let legacyServerURL = "sync.serverURL"
    }

    public init(library: DocumentListViewModel, directory: URL, deviceName: String,
                serverURL: String = SyncController.bundledServerURL(),
                defaults: UserDefaults = .standard,
                makeKeys: @escaping () -> any AccountKeyProviding = SyncController.defaultKeys) {
        self.library = library
        self.directory = directory
        self.deviceName = deviceName
        self.defaults = defaults
        self.makeKeys = makeKeys
        enabled = defaults.bool(forKey: Keys.enabled)
        self.serverURL = serverURL
        defaults.removeObject(forKey: Keys.legacyServerURL)
        // Sync a few seconds after the author stops editing (each save marks the library).
        editsDebounce = library.$saveState
            .filter { $0 == .saved }
            .debounce(for: .seconds(5), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.engine?.sync() }
    }

    /// The server this build syncs with: `QUIRE_SYNC_URL` from the environment (a dev
    /// override, e.g. in the Xcode scheme), else the address baked into Info.plist, else
    /// a quire-api on this machine.
    public nonisolated static func bundledServerURL(bundle: Bundle = .main,
                                                    environment: [String: String] = ProcessInfo.processInfo.environment) -> String {
        let candidates = [environment["QUIRE_SYNC_URL"], bundle.object(forInfoDictionaryKey: serverURLInfoKey) as? String]
        return candidates.compactMap { $0 }.first { normalizedURL($0) != nil } ?? defaultServerURL
    }

    /// `bundledServerURL()` parsed, or `nil` when it isn't a valid http(s) address.
    public nonisolated static func bundledBaseURL() -> URL? {
        normalizedURL(bundledServerURL())
    }

    /// Development override first (`QUIRE_ACCOUNT_KEY`), then the iCloud-backed key.
    public nonisolated static func defaultKeys() -> any AccountKeyProviding {
        FixedAccountKey.fromEnvironment() ?? CloudKitAccountKeyStore()
    }

    /// Applies the current settings: stops, rebuilds or starts the engine.
    public func apply() {
        engine?.stop()
        engine = nil
        bag.removeAll()
        guard enabled else {
            status = .off("A sincronização está desligada.")
            return
        }
        guard let url = Self.normalizedURL(serverURL) else {
            status = .off("Endereço do servidor inválido.")
            return
        }
        let engine = SyncEngine(library: library, api: SyncAPIClient(baseURL: url), keys: makeKeys(),
                                stateStore: FileSyncStateStore(directory: directory), deviceName: deviceName,
                                backup: { [directory] in try LibraryBackup.make(of: directory) })
        engine.$status.sink { [weak self] in self?.status = $0 }.store(in: &bag)
        self.engine = engine
        engine.start()
    }

    public func syncNow() { engine?.sync() }

    public func appBecameActive() { engine?.sync() }

    nonisolated static func normalizedURL(_ text: String) -> URL? {
        var trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if !trimmed.hasSuffix("/") { trimmed += "/" }
        guard let url = URL(string: trimmed), let scheme = url.scheme, ["http", "https"].contains(scheme), url.host != nil else { return nil }
        return url
    }

    /// One line for settings and the library footer.
    public var statusText: String {
        switch status {
        case .off(let reason): return reason
        case .syncing: return "Sincronizando…"
        case .failed(let reason): return reason
        case .idle(let date?): return "Sincronizado \(date.formatted(.relative(presentation: .named)))"
        case .idle(nil): return "Pronto para sincronizar"
        }
    }
}

/// Copies the whole documents folder aside before the first sync, so nothing a sync bug
/// could do is unrecoverable: `<Application Support>/Quire/Backups/<date>/`.
public enum LibraryBackup {
    @discardableResult
    public static func make(of directory: URL, at date: Date = Date(), fileManager: FileManager = .default) throws -> URL {
        let stamp = date.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).timeSeparator(.omitted))
        let destination = directory.deletingLastPathComponent()
            .appendingPathComponent("Backups", isDirectory: true)
            .appendingPathComponent("antes-do-sync-\(stamp)", isDirectory: true)
        try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        if fileManager.fileExists(atPath: directory.path) {
            try fileManager.copyItem(at: directory, to: destination)
        } else {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        }
        return destination
    }
}
