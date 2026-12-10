// Library behavior against an in-memory store: selection, edits, autosave and search.

import QuireDomain
import XCTest
@testable import QuireDocuments

final class DocumentStoreFake: DocumentStoring, @unchecked Sendable {
    var index: [DocumentMeta] = []
    var bodies: [UUID: String] = [:]
    var removed: [UUID] = []
    var indexError: Error?
    var writeError: Error?

    func prepare() throws {}

    func loadIndex() throws -> [DocumentMeta] {
        if let indexError { throw indexError }
        return index
    }

    func saveIndex(_ documents: [DocumentMeta]) throws { index = documents }
    func readBody(_ id: UUID) -> String { bodies[id] ?? "" }

    func writeBody(_ id: UUID, _ text: String) throws {
        if let writeError { throw writeError }
        bodies[id] = text
    }

    func removeDocument(_ id: UUID) { removed.append(id) }

    var folders: [Folder] = []
    func loadFolders() throws -> [Folder] { folders }
    func saveFolders(_ newFolders: [Folder]) throws { folders = newFolders }
}

@MainActor
final class DocumentListViewModelTests: XCTestCase {
    private func makeSUT(store: DocumentStoreFake = DocumentStoreFake()) -> (sut: DocumentListViewModel, store: DocumentStoreFake) {
        (DocumentListViewModel(documents: store, debounce: .milliseconds(1)), store)
    }

    func test_create_selectsNewDocumentAndPersistsIndex() {
        let (sut, store) = makeSUT()

        let doc = sut.create(title: "Draft")

        XCTAssertEqual(sut.selectedID, doc.id)
        XCTAssertEqual(store.index.map(\.title), ["Draft"])
    }

    func test_rename_whenBlank_fallsBackToUntitled() {
        let (sut, _) = makeSUT()
        let doc = sut.create(title: "Draft")

        sut.rename(doc.id, to: "   ")

        XCTAssertEqual(sut.documents.first?.title, "Sem título")
    }

    func test_delete_removesDocumentAndSelectsTheNext() {
        let (sut, store) = makeSUT()
        let first = sut.create(title: "One")
        let second = sut.create(title: "Two")

        sut.delete(second.id)

        XCTAssertEqual(sut.selectedID, first.id)
        XCTAssertEqual(store.removed, [second.id])
        XCTAssertEqual(store.index.map(\.id), [first.id])
    }

    func test_updateBody_marksSavingAndBuildsSnippetFromFirstProseLine() {
        let (sut, _) = makeSUT()
        let doc = sut.create()

        sut.updateBody(doc.id, "# Title\n\n**Hello** world")

        XCTAssertEqual(sut.saveState, .saving)
        XCTAssertEqual(sut.documents.first?.snippet, "Hello world")
    }

    func test_flush_writesBodyAndMarksSaved() {
        let (sut, store) = makeSUT()
        let doc = sut.create()
        sut.updateBody(doc.id, "text")

        sut.flush()

        XCTAssertEqual(store.bodies[doc.id], "text")
        XCTAssertEqual(sut.saveState, .saved)
    }

    func test_flush_whenWriteFails_marksFailed() {
        let (sut, store) = makeSUT()
        store.writeError = StorageError.unwritable("disk full")
        let doc = sut.create()

        sut.updateBody(doc.id, "text")
        sut.flush()

        guard case .failed = sut.saveState else { return XCTFail("expected failed, got \(sut.saveState)") }
    }

    func test_filtered_matchesTitleAndBodyIgnoringCase() {
        let (sut, _) = makeSUT()
        let doc = sut.create(title: "Plans")
        sut.updateBody(doc.id, "buy MILK")
        _ = sut.create(title: "Other")

        XCTAssertEqual(sut.filtered(by: "plan").count, 1)
        XCTAssertEqual(sut.filtered(by: "milk").count, 1)
        XCTAssertEqual(sut.filtered(by: "  ").count, 2)
    }

    func test_filtered_whenIndexIsStale_stillFindsTheCurrentBody() {
        // Regression: create() seeds the index with "", and the background reindex
        // triggered by updateBody is async — filtered(by:) must not trust a stale (or
        // not-yet-caught-up) index entry over the real, current body.
        let (sut, _) = makeSUT()
        let doc = sut.create(title: "Untitled")

        sut.updateBody(doc.id, "buy MILK") // index write enqueued, deliberately not awaited

        XCTAssertEqual(sut.filtered(by: "milk").map(\.id), [doc.id])
    }

    func test_init_whenIndexUnreadable_reportsLoadError() {
        let store = DocumentStoreFake()
        store.indexError = StorageError.unreadable("denied")

        let (sut, _) = makeSUT(store: store)

        XCTAssertNotNil(sut.loadError)
        XCTAssertEqual(sut.documents, [])
    }

    func test_init_sortsByMostRecentlyModifiedAndSelectsFirst() {
        let store = DocumentStoreFake()
        let old = DocumentMeta(id: UUID(), title: "Old", created: .distantPast, modified: .distantPast, snippet: "")
        let recent = DocumentMeta(id: UUID(), title: "Recent", created: .now, modified: .now, snippet: "")
        store.index = [old, recent]

        let (sut, _) = makeSUT(store: store)

        XCTAssertEqual(sut.documents.map(\.title), ["Recent", "Old"])
        XCTAssertEqual(sut.selectedID, recent.id)
    }

    func test_warmSearchIndex_populatesInParallelAndFiltersFindBodyOnlyMatches() {
        let store = DocumentStoreFake()
        let ids = (0..<20).map { _ in
            DocumentMeta(id: UUID(), title: "Untitled", created: .now, modified: .now, snippet: "")
        }
        store.index = ids
        for meta in ids { store.bodies[meta.id] = "nothing interesting" }
        let needle = ids[7]
        store.bodies[needle.id] = "the secret ingredient is nutmeg"

        let (sut, _) = makeSUT(store: store)
        let warmed = expectation(description: "search index warmed")
        sut.warmSearchIndex { warmed.fulfill() }
        wait(for: [warmed], timeout: 2)

        XCTAssertEqual(sut.searchIndex.count, ids.count)
        XCTAssertEqual(sut.filtered(by: "nutmeg").map(\.id), [needle.id])
    }

    func test_updateBody_reindexesInBackgroundSoFilteredFindsTheNewText() {
        let (sut, _) = makeSUT()
        let doc = sut.create(title: "Untitled")

        sut.updateBody(doc.id, "a reference to xylophone practice")
        sut.waitForPendingIndexing()

        XCTAssertEqual(sut.filtered(by: "xylophone").map(\.id), [doc.id])
    }

    func test_delete_removesTheDocumentFromTheSearchIndex() {
        let (sut, _) = makeSUT()
        let doc = sut.create(title: "Untitled")
        sut.updateBody(doc.id, "marmalade")
        sut.waitForPendingIndexing() // confirms it really was indexed, not matched by fallback
        XCTAssertEqual(sut.searchIndex.text(for: doc.id), "marmalade")

        sut.delete(doc.id)
        sut.waitForPendingIndexing()

        XCTAssertNil(sut.searchIndex.text(for: doc.id))
    }

    func test_createFolder_addsItAndPersists() {
        let (sut, store) = makeSUT()

        let folder = sut.createFolder(name: "Poemas")

        XCTAssertEqual(sut.folders.map(\.name), ["Poemas"])
        XCTAssertEqual(store.folders.map(\.id), [folder.id])
    }

    func test_renameFolder_updatesNameAndPersists() {
        let (sut, store) = makeSUT()
        let folder = sut.createFolder(name: "Poemas")

        sut.renameFolder(folder.id, to: "Ensaios")

        XCTAssertEqual(sut.folders.first?.name, "Ensaios")
        XCTAssertEqual(store.folders.first?.name, "Ensaios")
    }

    func test_move_setsFolderIDAndPersistsIndex() {
        let (sut, store) = makeSUT()
        let doc = sut.create(title: "Draft")
        let folder = sut.createFolder(name: "Poemas")

        sut.move(doc.id, to: folder.id)

        XCTAssertEqual(sut.documents.first?.folderID, folder.id)
        XCTAssertEqual(store.index.first?.folderID, folder.id)
    }

    func test_move_withNilFolderID_movesDocumentBackToRoot() {
        let (sut, _) = makeSUT()
        let doc = sut.create(title: "Draft")
        let folder = sut.createFolder(name: "Poemas")
        sut.move(doc.id, to: folder.id)

        sut.move(doc.id, to: nil)

        XCTAssertNil(sut.documents.first?.folderID)
    }

    func test_deleteFolder_neverDeletesItsDocuments_movesThemToRoot() {
        let (sut, store) = makeSUT()
        let doc = sut.create(title: "Draft")
        let folder = sut.createFolder(name: "Poemas")
        sut.move(doc.id, to: folder.id)

        sut.deleteFolder(folder.id)

        XCTAssertTrue(sut.folders.isEmpty)
        XCTAssertEqual(sut.documents.map(\.id), [doc.id])
        XCTAssertNil(sut.documents.first?.folderID)
        XCTAssertTrue(store.removed.isEmpty, "deleteFolder must never remove a document")
    }
}
