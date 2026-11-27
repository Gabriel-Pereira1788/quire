// Library behavior against an in-memory store: selection, edits, autosave and search.

import QuireDomain
import XCTest
@testable import QuireDocuments

final class DocumentStoreFake: DocumentStoring {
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
}
