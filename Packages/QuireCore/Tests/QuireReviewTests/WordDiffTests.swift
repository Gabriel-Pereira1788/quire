import XCTest
@testable import QuireReview

final class WordDiffTests: XCTestCase {
    func test_diff_whenTextsDiffer_reconstructsBothSides() {
        let original = "Some friction is where the thinking actually happens."
        let revised = "Some friction is where thinking happens, quietly."

        let segments = WordDiff.diff(original, revised)

        XCTAssertEqual(segments.filter { $0.op != .inserted }.map(\.text).joined(), original)
        XCTAssertEqual(segments.filter { $0.op != .removed }.map(\.text).joined(), revised)
    }

    func test_diff_whenTextsAreIdentical_returnsSingleSameSegment() {
        XCTAssertEqual(WordDiff.diff("one two", "one two"), [.init(op: .same, text: "one two")])
    }

    func test_diff_whenBothEmpty_returnsNoSegments() {
        XCTAssertEqual(WordDiff.diff("", ""), [])
    }

    func test_diff_whenOriginalEmpty_returnsSingleInsertion() {
        XCTAssertEqual(WordDiff.diff("", "new"), [.init(op: .inserted, text: "new")])
    }

    func test_diff_whenRevisedEmpty_returnsSingleRemoval() {
        XCTAssertEqual(WordDiff.diff("old", ""), [.init(op: .removed, text: "old")])
    }

    func test_tokenize_splitsWordsAndWhitespaceRuns() {
        XCTAssertEqual(WordDiff.tokenize("a  b\nc"), ["a", "  ", "b", "\n", "c"])
    }

    func test_changeCount_countsRunsOfChangesNotWords() {
        XCTAssertEqual(WordDiff.changeCount(original: "keep one two end", revised: "keep uno end"), 1)
        XCTAssertEqual(WordDiff.changeCount(original: "a b c d", revised: "x b y d"), 2)
        XCTAssertEqual(WordDiff.changeCount(original: "same", revised: "same"), 0)
    }
}
