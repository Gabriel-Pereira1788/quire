import XCTest
@testable import Quire

final class WordDiffTests: XCTestCase {
    func testReconstructsBothSides() {
        let a = "Some friction is where the thinking actually happens."
        let b = "Some friction is where thinking happens, quietly."
        let segs = WordDiff.diff(a, b)
        XCTAssertEqual(segs.filter { $0.op != .inserted }.map(\.text).joined(), a)
        XCTAssertEqual(segs.filter { $0.op != .removed }.map(\.text).joined(), b)
    }

    func testIdenticalIsSingleSameSegment() {
        XCTAssertEqual(WordDiff.diff("one two", "one two"), [.init(op: .same, text: "one two")])
    }
}

final class PromptParsingTests: XCTestCase {
    func testParsesRevision() {
        let r = Prompts.parseRevision("<revision>New text.</revision>\n<intent>reorders</intent>\n<notes>\n- Moved evidence first\n- Cut filler\n</notes>")
        XCTAssertEqual(r?.text, "New text.")
        XCTAssertEqual(r?.intent, .reorders)
        XCTAssertEqual(r?.notes, ["Moved evidence first", "Cut filler"])
    }

    func testMissingRevisionIsNil() {
        XCTAssertNil(Prompts.parseRevision("Sorry, I can't."))
    }

    func testDemoCleanupIsMechanical() {
        XCTAssertEqual(DemoProvider.mechanicalCleanup("it  actually works . really"), "It works. Really")
    }
}

@MainActor
final class DocumentListViewModelTests: XCTestCase {
    func testCreateEditPersistReload() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = DocumentListViewModel(directory: dir, debounce: .milliseconds(1))
        let doc = store.create(title: "Draft")
        store.updateBody(doc.id, "# Hello\n\nFirst line of text.")
        store.flush()

        let reopened = DocumentListViewModel(directory: dir)
        XCTAssertEqual(reopened.documents.map(\.title), ["Draft"])
        XCTAssertEqual(reopened.body(for: doc.id), "# Hello\n\nFirst line of text.")
        XCTAssertEqual(reopened.documents.first?.snippet, "First line of text.")
        XCTAssertEqual(reopened.filtered(by: "first").count, 1)
        XCTAssertEqual(reopened.filtered(by: "nothing").count, 0)
    }
}
