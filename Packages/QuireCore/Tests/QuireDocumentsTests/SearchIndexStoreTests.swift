// Thread-safety of the GCD-protected search index: see docs/adr/0003-concurrency.md.
// `concurrentPerform` schedules its iterations across multiple threads; under Thread
// Sanitizer (enabled for this scheme — ADR 0003) this test fails immediately if
// `SearchIndexStore`'s private serial queue is ever bypassed or removed, because the
// backing dictionary would then be mutated from several threads at once.

import XCTest
@testable import QuireDocuments

final class SearchIndexStoreTests: XCTestCase {
    func test_concurrentWritesAndReads_neverCorruptOrCrash() {
        let store = SearchIndexStore()
        let ids = (0..<200).map { _ in UUID() }

        // Every iteration both writes its own entry and reads another concurrently —
        // real cross-thread contention on the one shared dictionary, the mix that
        // matters here since the store has two independent GCD write paths (warm-load's
        // `DispatchGroup` fan-out, the indexing `OperationQueue`) plus a main-actor reader.
        DispatchQueue.concurrentPerform(iterations: ids.count) { index in
            let id = ids[index]
            store.set("document \(id)", for: id)
            _ = store.contains(ids[(index + 1) % ids.count], matching: "document")
        }

        XCTAssertEqual(store.count, ids.count)
        for id in ids {
            XCTAssertEqual(store.text(for: id), "document \(id)")
        }
    }

    func test_remove_dropsTheEntry() {
        let store = SearchIndexStore()
        let id = UUID()
        store.set("draft", for: id)
        XCTAssertTrue(store.contains(id, matching: "draft"))

        store.remove(id)

        XCTAssertNil(store.text(for: id))
        XCTAssertFalse(store.contains(id, matching: "draft"))
    }

    func test_contains_isCaseInsensitiveAndMissingIsFalse() {
        let store = SearchIndexStore()
        let id = UUID()
        store.set("Buy MILK today", for: id)

        XCTAssertTrue(store.contains(id, matching: "milk"))
        XCTAssertFalse(store.contains(id, matching: "bread"))
        XCTAssertFalse(store.contains(UUID(), matching: "milk"))
    }
}
