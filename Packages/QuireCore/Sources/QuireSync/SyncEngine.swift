import Foundation
import QuireDocuments
import QuireDomain
import QuirePersistence

/// Two-way sync of documents and folders between this device's library and quire-api.
///
/// The library on disk stays the source of truth (offline first); the server is a second
/// copy that lets the other devices catch up. Rules, all aimed at never losing text:
/// - Before the very first sync the whole library is backed up (`backup`).
/// - First sync only adds: local items go up with their own UUIDs, remote ones come down.
/// - A remote change overwrites a local item only if that item didn't change here since the
///   last sync. If both changed, the local version is kept as a copy and the remote one
///   takes the original's place — both survive.
/// - Deletions are not propagated yet: a delete stays on the device where it happened.
@MainActor
public final class SyncEngine: ObservableObject {
    public enum Status: Equatable {
        case off(String)
        case idle(lastSync: Date?)
        case syncing
        case failed(String)
    }

    @Published public private(set) var status: Status

    private let library: DocumentListViewModel
    private let api: SyncAPIClient
    private let keys: any AccountKeyProviding
    private let stateStore: any SyncStateStoring
    private let backup: () throws -> Void
    private let deviceName: String
    private let tokens: SessionTokens
    private var state: SyncState
    private var running: Task<Void, Never>?
    private var again = false
    private var loop: Task<Void, Never>?

    public init(library: DocumentListViewModel, api: SyncAPIClient, keys: any AccountKeyProviding,
                stateStore: any SyncStateStoring, deviceName: String,
                tokenService: String = SessionTokens.defaultService, backup: @escaping () throws -> Void) {
        self.library = library
        self.api = api
        self.keys = keys
        self.stateStore = stateStore
        self.deviceName = deviceName
        self.tokens = SessionTokens(api: api, keys: keys, service: tokenService)
        self.backup = backup
        self.state = stateStore.load()
        self.status = .idle(lastSync: nil)
    }

    /// Syncs now and then every `interval` while the app runs.
    public func start(every interval: Duration = .seconds(60)) {
        sync()
        loop?.cancel()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                self?.sync()
            }
        }
    }

    public func stop() {
        loop?.cancel()
        loop = nil
    }

    /// Runs one sync, or queues one more if a sync is already running.
    public func sync() {
        guard running == nil else { again = true; return }
        running = Task { [weak self] in
            await self?.runOnce()
            guard let self else { return }
            self.running = nil
            if self.again { self.again = false; self.sync() }
        }
    }

    /// For tests: a full sync, awaited.
    public func syncNow() async {
        await runOnce()
    }

    // MARK: Pass

    private func runOnce() async {
        status = .syncing
        do {
            if !state.backedUp {
                try backup()
                state.backedUp = true
                try stateStore.save(state)
            }
            let token = try await tokens.current()
            do {
                try await pass(token: token)
            } catch SyncError.unauthorized {
                tokens.discard()
                try await pass(token: try await tokens.current())
            }
            status = .idle(lastSync: Date())
        } catch let error as SyncError {
            status = .failed(error.localizedDescription)
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    private func pass(token: String) async throws {
        library.flush()
        try await pullFolders(token: token)
        try await pullDocuments(token: token)
        try await pushFolders(token: token)
        try await pushDocuments(token: token)
        try stateStore.save(state)
    }

    // MARK: Fingerprints

    private func fingerprint(_ folder: Folder) -> String { SyncState.fingerprint(folder.name) }

    private func fingerprint(_ meta: DocumentMeta, body: String) -> String {
        SyncState.fingerprint(meta.title, body, meta.folderID?.uuidString ?? "")
    }

    private func fingerprint(_ remote: RemoteDocument) -> String {
        SyncState.fingerprint(remote.title, remote.body, remote.folderId?.uuidString ?? "")
    }

    // MARK: Pull

    private func pullFolders(token: String) async throws {
        var page: FolderPage
        repeat {
            page = try await api.folders(since: state.foldersCursor, token: token)
            for remote in page.folders where remote.deletedAt == nil { apply(remote) }
            state.foldersCursor = page.cursor
        } while page.hasMore
    }

    private func apply(_ remote: RemoteFolder) {
        let local = library.folders.first { $0.id == remote.id }
        let known = state.folders[remote.id]
        if let local, let known, fingerprint(local) != known.fingerprint {
            // Renamed here too: keep the local name (it goes up next), just learn the version.
            state.folders[remote.id]?.version = remote.version
            return
        }
        let folder = Folder(id: remote.id, name: remote.name, created: local?.created ?? remote.createdAt)
        library.applySyncedFolder(folder)
        state.folders[remote.id] = .init(version: remote.version, fingerprint: fingerprint(folder))
    }

    private func pullDocuments(token: String) async throws {
        var page: DocumentPage
        repeat {
            page = try await api.documents(since: state.documentsCursor, token: token)
            for remote in page.documents { apply(remote) }
            state.documentsCursor = page.cursor
        } while page.hasMore
    }

    private func apply(_ remote: RemoteDocument) {
        if remote.deletedAt != nil {
            // Deleted elsewhere: keep it here (deletes don't propagate yet); remember the
            // version so a later edit here resurrects it on the server.
            state.documents[remote.id]?.version = remote.version
            return
        }
        let known = state.documents[remote.id]
        if known?.version == remote.version { return }   // our own write echoing back
        if let local = library.documents.first(where: { $0.id == remote.id }) {
            let localPrint = fingerprint(local, body: library.body(for: local.id))
            if localPrint == fingerprint(remote) {
                state.documents[remote.id] = .init(version: remote.version, fingerprint: localPrint)
                return
            }
            // Both changed (or never synced yet different): the local text survives as a copy.
            if known == nil || localPrint != known?.fingerprint { keepCopy(of: local) }
        }
        overwriteLocal(with: remote)
    }

    private func overwriteLocal(with remote: RemoteDocument) {
        let meta = DocumentMeta(id: remote.id, title: remote.title, created: remote.createdAt,
                                modified: remote.updatedAt, snippet: "", folderID: remote.folderId)
        library.applySyncedDocument(meta, body: remote.body)
        state.documents[remote.id] = .init(version: remote.version, fingerprint: fingerprint(remote))
    }

    /// Saves the local version of a conflicting document under a new id, so it is pushed as
    /// its own document and nothing typed on this device is lost.
    private func keepCopy(of local: DocumentMeta) {
        let copy = DocumentMeta(id: UUID(), title: "\(local.title) (cópia deste \(deviceName))", created: local.created,
                                modified: Date(), snippet: "", folderID: local.folderID)
        library.applySyncedDocument(copy, body: library.body(for: local.id))
    }

    // MARK: Push

    private func pushFolders(token: String) async throws {
        for folder in library.folders {
            let print = fingerprint(folder)
            let known = state.folders[folder.id]
            guard known?.fingerprint != print else { continue }
            var base = known?.version ?? 0
            for _ in 0..<2 {
                let body = SaveFolder(name: folder.name, createdAt: folder.created, updatedAt: Date(), baseVersion: base)
                switch try await api.put(folder: folder.id, body, token: token) {
                case .saved(let remote):
                    state.folders[folder.id] = .init(version: remote.version, fingerprint: print)
                case .conflict(let current):
                    // Folder names: last writer wins — retry on top of the server's version.
                    base = current?.version ?? 0
                    continue
                }
                break
            }
        }
    }

    private func pushDocuments(token: String) async throws {
        for meta in library.documents {
            let body = library.body(for: meta.id)
            let print = fingerprint(meta, body: body)
            let known = state.documents[meta.id]
            guard known?.fingerprint != print else { continue }
            let request = SaveDocument(title: meta.title, body: body, folderId: meta.folderID,
                                       createdAt: meta.created, updatedAt: meta.modified, baseVersion: known?.version ?? 0)
            switch try await api.put(document: meta.id, request, token: token) {
            case .saved(let remote):
                state.documents[meta.id] = .init(version: remote.version, fingerprint: print)
            case .conflict(let current?):
                if current.deletedAt != nil {
                    // Deleted on another device but edited here: bring it back with this text.
                    var revive = request
                    revive.baseVersion = current.version
                    if case .saved(let remote) = try await api.put(document: meta.id, revive, token: token) {
                        state.documents[meta.id] = .init(version: remote.version, fingerprint: print)
                    }
                } else {
                    // Changed on the server since our last pull: keep both, as in `apply`.
                    keepCopy(of: meta)
                    overwriteLocal(with: current)
                }
            case .conflict(nil):
                continue
            }
        }
    }
}
