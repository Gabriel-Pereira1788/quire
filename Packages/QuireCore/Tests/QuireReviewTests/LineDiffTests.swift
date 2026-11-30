import XCTest
@testable import QuireReview

final class LineDiffTests: XCTestCase {
    func test_diff_marksAddedAndRemovedLines() {
        let lines = LineDiff.diff("a\nb\nc", "a\nx\nc\nd")

        XCTAssertEqual(lines.map(\.op), [.same, .removed, .inserted, .same, .inserted])
        XCTAssertEqual(lines.map(\.text), ["a", "b", "x", "c", "d"])
    }

    func test_diff_fromEmpty_isAllInserted() {
        XCTAssertEqual(LineDiff.diff("", "um\ndois").map(\.op), [.inserted, .inserted])
    }

    func test_visible_foldsLinesFarFromChanges() {
        let lines = LineDiff.diff("1\n2\n3\n4\n5\n6", "1\n2\n3\n4\n5\n6\n7")

        XCTAssertEqual(LineDiff.visible(lines).map(\.text), ["6", "7"])
    }
}
