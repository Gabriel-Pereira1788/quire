import Foundation
import Combine
import QuireDomain

/// Presentation state for the document library: selection, save status, search,
/// debounced autosave. All file I/O is delegated to a `DocumentStoring`.
@MainActor
public final class DocumentListViewModel: ObservableObject {
    @Published public private(set) var documents: [DocumentMeta] = []
    @Published public var selectedID: UUID?
    @Published public private(set) var saveState: SaveState = .saved
    @Published public var loadError: String?

    private let repository: any DocumentStoring
    private var bodies: [UUID: String] = [:]
    private var pendingSave: [UUID: Task<Void, Never>] = [:]
    private let debounce: Duration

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
            meta.title.localizedCaseInsensitiveContains(needle) ||
            body(for: meta.id).localizedCaseInsensitiveContains(needle)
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

    // MARK: Private

    private func load() {
        do {
            try repository.prepare()
            documents = try repository.loadIndex().sorted { $0.modified > $1.modified }
            selectedID = documents.first?.id
        } catch {
            loadError = "Couldn’t read your library: \(error.localizedDescription)"
        }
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

    private static func snippet(from text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("#") } ?? ""
        let stripped = line.replacingOccurrences(of: #"[*_`>\-]+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        return String(stripped.prefix(120))
    }
}
