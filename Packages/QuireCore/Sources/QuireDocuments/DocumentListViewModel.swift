import Foundation
import Combine
import QuireDomain

/// Presentation state for the document library: selection, save status, search,
/// debounced autosave. All file I/O is delegated to a `DocumentStoring`.
@MainActor
public final class DocumentListViewModel: ObservableObject {
    @Published public private(set) var documents: [DocumentMeta] = []
    @Published public private(set) var folders: [Folder] = []
    @Published public var selectedID: UUID?
    @Published public private(set) var saveState: SaveState = .saved
    @Published public var loadError: String?

    private let repository: any DocumentStoring
    private var bodies: [UUID: String] = [:]
    private var pendingSave: [UUID: Task<Void, Never>] = [:]
    private let debounce: Duration

    /// Thread-safe cache of searchable body text, written off the main actor.
    let searchIndex = SearchIndexStore()

    /// Background indexing: one write per edit, decoupled from typing/autosave.
    /// `.utility` QoS — correctness matters, latency doesn't (search just becomes
    /// accurate a little after the edit, `filtered(by:)` falls back to a direct read
    /// in the meantime — see below). Serial (`maxConcurrentOperationCount = 1`) so a
    /// delete is always processed after any update already queued for that document —
    /// a bounded, ordered lane, not unordered parallelism.
    private let indexingQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "app.quire.documents.indexing"
        queue.qualityOfService = .utility
        queue.maxConcurrentOperationCount = 1
        return queue
    }()

    public init(documents: any DocumentStoring, debounce: Duration = .milliseconds(600)) {
        self.repository = documents
        self.debounce = debounce
        load()
    }

    // MARK: Queries

    public var selected: DocumentMeta? { documents.first { $0.id == selectedID } }

    public func filtered(by query: String) -> [DocumentMeta] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return documents }
        return documents.filter { meta in
            if meta.title.localizedCaseInsensitiveContains(needle) { return true }
            // Fast path: the index already confirms a match, no disk/cache hit needed.
            // It can only ever add a (rare, momentary, self-healing) false positive from
            // stale content — never hide a real match — because a "no" here always
            // falls through to the authoritative, always-current `body(for:)` below.
            if searchIndex.contains(meta.id, matching: needle) { return true }
            return body(for: meta.id).localizedCaseInsensitiveContains(needle)
        }
    }

    public func body(for id: UUID) -> String {
        if let cached = bodies[id] { return cached }
        let text = repository.readBody(id)
        bodies[id] = text
        return text
    }

    // MARK: Mutations

    @discardableResult
    public func create(title: String = "Sem título") -> DocumentMeta {
        let now = Date()
        let meta = DocumentMeta(id: UUID(), title: title, created: now, modified: now, snippet: "")
        documents.insert(meta, at: 0)
        bodies[meta.id] = ""
        selectedID = meta.id
        writeBody(meta.id, "")
        writeIndex()
        searchIndex.set("", for: meta.id)
        return meta
    }

    public func rename(_ id: UUID, to newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return }
        documents[index].title = trimmed.isEmpty ? "Sem título" : trimmed
        documents[index].modified = Date()
        writeIndex()
    }

    public func delete(_ id: UUID) {
        pendingSave[id]?.cancel()
        documents.removeAll { $0.id == id }
        bodies[id] = nil
        repository.removeDocument(id)
        if selectedID == id { selectedID = documents.first?.id }
        writeIndex()
        // Queued, not called directly: must land after any update already queued for
        // this id (the serial `indexingQueue` guarantees that ordering).
        indexingQueue.addOperation { [searchIndex] in
            searchIndex.remove(id)
        }
    }

    // MARK: Folders

    /// Folders are flat — no nesting, a document belongs to at most one.
    @discardableResult
    public func createFolder(name: String) -> Folder {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = Folder(id: UUID(), name: trimmed.isEmpty ? "Nova pasta" : trimmed, created: Date())
        folders.append(folder)
        writeFolders()
        return folder
    }

    public func renameFolder(_ id: UUID, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        folders[index].name = trimmed.isEmpty ? "Nova pasta" : trimmed
        writeFolders()
    }

    /// Documents inside are never deleted — they move back to the root (`folderID = nil`).
    /// Only `delete(_:)`, called explicitly per document, removes a document.
    public func deleteFolder(_ id: UUID) {
        folders.removeAll { $0.id == id }
        for index in documents.indices where documents[index].folderID == id {
            documents[index].folderID = nil
        }
        writeFolders()
        writeIndex()
    }

    /// `folderID: nil` moves the document back to the root.
    public func move(_ documentID: UUID, to folderID: UUID?) {
        guard let index = documents.firstIndex(where: { $0.id == documentID }) else { return }
        documents[index].folderID = folderID
        writeIndex()
    }

    /// Called on every keystroke; persists after a short pause.
    public func updateBody(_ id: UUID, _ text: String) {
        guard bodies[id] != text else { return }
        bodies[id] = text
        if let index = documents.firstIndex(where: { $0.id == id }) {
            documents[index].modified = Date()
            documents[index].snippet = Self.snippet(from: text)
            // Keep most-recently-edited first without jumping the list while typing in it.
        }
        saveState = .saving
        pendingSave[id]?.cancel()
        pendingSave[id] = Task { [weak self, debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled, let self else { return }
            self.flush(id)
        }
        // Reindex off the main actor; search sees the new text once this completes,
        // and falls back to a direct read (`body(for:)`) until then — see `filtered(by:)`.
        indexingQueue.addOperation { [searchIndex] in
            searchIndex.set(text, for: id)
        }
    }

    /// Writes immediately (window close, document switch, quit).
    public func flush(_ id: UUID? = nil) {
        let ids = id.map { [$0] } ?? Array(pendingSave.keys)
        for id in ids {
            pendingSave[id]?.cancel()
            pendingSave[id] = nil
            writeBody(id, bodies[id] ?? "")
        }
        writeIndex()
    }

    // MARK: Sync

    /// Writes a document that arrived from another device: body to disk, metadata into the
    /// index, search reindexed. Replaces a local copy with the same id or adds a new one.
    /// The sync engine only calls this after deciding nothing local would be lost.
    public func applySyncedDocument(_ meta: DocumentMeta, body: String) {
        pendingSave[meta.id]?.cancel()
        pendingSave[meta.id] = nil
        var incoming = meta
        incoming.snippet = Self.snippet(from: body)
        bodies[meta.id] = body
        writeBody(meta.id, body)
        if let index = documents.firstIndex(where: { $0.id == meta.id }) {
            documents[index] = incoming
        } else {
            let position = documents.firstIndex { $0.modified < incoming.modified } ?? documents.endIndex
            documents.insert(incoming, at: position)
            if selectedID == nil { selectedID = incoming.id }
        }
        writeIndex()
        indexingQueue.addOperation { [searchIndex] in searchIndex.set(body, for: meta.id) }
    }

    /// A folder that arrived from another device: added, or renamed in place.
    public func applySyncedFolder(_ folder: Folder) {
        if let index = folders.firstIndex(where: { $0.id == folder.id }) {
            folders[index] = folder
        } else {
            folders.append(folder)
        }
        writeFolders()
    }

    // MARK: Private

    private func load() {
        do {
            try repository.prepare()
            documents = try repository.loadIndex().sorted { $0.modified > $1.modified }
            selectedID = documents.first?.id
            warmSearchIndex()
        } catch {
            loadError = "Couldn’t read your library: \(error.localizedDescription)"
        }
        // Folders are secondary: a store predating this feature, or a transient read
        // failure, falls back to "no folders" rather than blocking the whole library.
        folders = (try? repository.loadFolders()) ?? []
    }

    /// Reads every document's body in parallel (one `DispatchGroup`-tracked task per
    /// document on a global concurrent queue) and feeds the search index, so the first
    /// search after opening a large library doesn't wait on sequential disk reads.
    /// `completion` runs on the main queue once every read has landed — tests use it
    /// for a deterministic wait instead of a sleep; production fires and forgets
    /// (`filtered(by:)` already has a correct, if slower, fallback for anything not
    /// indexed yet).
    func warmSearchIndex(completion: (() -> Void)? = nil) {
        let group = DispatchGroup()
        for id in documents.map(\.id) {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async { [repository, searchIndex] in
                searchIndex.set(repository.readBody(id), for: id)
                group.leave()
            }
        }
        group.notify(queue: .main) { completion?() }
    }

    /// Test-only synchronization point: blocks until every scheduled background index
    /// write has completed. Production never calls this — the whole point of the
    /// background queue is to not block anything.
    func waitForPendingIndexing() {
        indexingQueue.waitUntilAllOperationsAreFinished()
    }

    private func writeBody(_ id: UUID, _ text: String) {
        do {
            try repository.writeBody(id, text)
            saveState = .saved
        } catch {
            saveState = .failed(error.localizedDescription)
        }
    }

    private func writeIndex() {
        do {
            try repository.saveIndex(documents)
        } catch {
            saveState = .failed(error.localizedDescription)
        }
    }

    private func writeFolders() {
        try? repository.saveFolders(folders)
    }

    private static func snippet(from text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("#") } ?? ""
        let stripped = line.replacingOccurrences(of: #"[*_`>\-]+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        return String(stripped.prefix(120))
    }
}
