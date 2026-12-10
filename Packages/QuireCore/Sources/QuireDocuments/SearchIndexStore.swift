import Foundation

/// Thread-safe cache of searchable text (document body) keyed by document ID.
///
/// Written from two independent producers that never run on the main actor —
/// `DocumentListViewModel.warmSearchIndex` (a `DispatchGroup` fan-out across every
/// document when the library opens) and its background indexing `OperationQueue`
/// (one write per edit) — and read from the main actor during `filtered(by:)`.
///
/// Protected by a private serial `DispatchQueue` rather than an `actor`: see
/// `docs/adr/0003-concurrency.md` for why — in short, every other write path into
/// this type is already GCD (`DispatchGroup`, `OperationQueue`), so a GCD queue here
/// keeps one concurrency idiom for the whole feature instead of mixing actor
/// isolation with raw GCD code a few lines apart.
final class SearchIndexStore: @unchecked Sendable {
    private let queue = DispatchQueue(label: "app.quire.documents.search-index")
    private var storage: [UUID: String] = [:]

    /// Asynchronous write — used by background producers that don't need to block
    /// on completion (the indexing `OperationQueue`, the warm-load fan-out).
    func set(_ text: String, for id: UUID) {
        queue.async { [weak self] in
            self?.storage[id] = text
        }
    }

    func remove(_ id: UUID) {
        queue.async { [weak self] in
            self?.storage.removeValue(forKey: id)
        }
    }

    /// Synchronous read — used by `filtered(by:)` on the main actor. Blocking here
    /// is fine: the queue only ever holds this dictionary and a handful of writers.
    func contains(_ id: UUID, matching query: String) -> Bool {
        queue.sync { storage[id]?.localizedCaseInsensitiveContains(query) ?? false }
    }

    /// Test/debug hook: the indexed text for a document, or `nil` if not indexed yet.
    func text(for id: UUID) -> String? {
        queue.sync { storage[id] }
    }

    var count: Int {
        queue.sync { storage.count }
    }
}
