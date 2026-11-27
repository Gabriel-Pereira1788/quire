import QuirePersistence
import XCTest
@testable import Quire

@MainActor
final class DocumentListViewModelTests: XCTestCase {
    func testCreateEditPersistReload() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = DocumentListViewModel(documents: DocumentRepository(directory: dir), debounce: .milliseconds(1))
        let doc = store.create(title: "Draft")
        store.updateBody(doc.id, "# Hello\n\nFirst line of text.")
        store.flush()

        let reopened = DocumentListViewModel(documents: DocumentRepository(directory: dir))
        XCTAssertEqual(reopened.documents.map(\.title), ["Draft"])
        XCTAssertEqual(reopened.body(for: doc.id), "# Hello\n\nFirst line of text.")
        XCTAssertEqual(reopened.documents.first?.snippet, "First line of text.")
        XCTAssertEqual(reopened.filtered(by: "first").count, 1)
        XCTAssertEqual(reopened.filtered(by: "nothing").count, 0)
    }
}
