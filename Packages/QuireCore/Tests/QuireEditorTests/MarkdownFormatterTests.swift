import XCTest
@testable import QuireEditor

final class MarkdownFormatterTests: XCTestCase {
    private typealias Result = (text: String, selection: NSRange)

    private func apply(_ format: MarkdownFormat, to text: String, selecting range: NSRange) -> Result {
        let edit = MarkdownFormatter.edit(format, in: text, selection: range)
        let result = (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
        return (result, edit.selection)
    }

    private func selected(_ result: Result) -> String {
        (result.text as NSString).substring(with: result.selection)
    }

    func test_bold_whenTextSelected_wrapsItAndKeepsItSelected() {
        let result = apply(.bold, to: "say hello now", selecting: NSRange(location: 4, length: 5))

        XCTAssertEqual(result.text, "say **hello** now")
        XCTAssertEqual(selected(result), "hello")
    }

    func test_bold_whenNothingSelected_insertsMarkersWithCaretBetween() {
        let result = apply(.bold, to: "ab", selecting: NSRange(location: 1, length: 0))

        XCTAssertEqual(result.text, "a****b")
        XCTAssertEqual(result.selection, NSRange(location: 3, length: 0))
    }

    func test_bold_whenSelectionIncludesMarkers_removesThem() {
        let result = apply(.bold, to: "a **b** c", selecting: NSRange(location: 2, length: 5))

        XCTAssertEqual(result.text, "a b c")
        XCTAssertEqual(selected(result), "b")
    }

    func test_bold_whenSelectionIsInsideMarkers_removesThem() {
        let result = apply(.bold, to: "a **b** c", selecting: NSRange(location: 4, length: 1))

        XCTAssertEqual(result.text, "a b c")
        XCTAssertEqual(selected(result), "b")
    }

    func test_italic_wrapsWithSingleAsterisks() {
        XCTAssertEqual(apply(.italic, to: "an idea", selecting: NSRange(location: 3, length: 4)).text, "an *idea*")
    }

    func test_italic_whenInsideBold_doesNotMistakeItForItalic() {
        let result = apply(.italic, to: "**bold**", selecting: NSRange(location: 2, length: 4))

        XCTAssertEqual(result.text, "***bold***")
    }

    func test_italic_whenInsideItalic_removesIt() {
        XCTAssertEqual(apply(.italic, to: "an *idea*", selecting: NSRange(location: 4, length: 4)).text, "an idea")
    }

    func test_heading_cyclesFromNoneToThreeAndBack() {
        var text = "Title"
        var levels: [String] = []
        for _ in 0..<4 {
            text = apply(.heading, to: text, selecting: NSRange(location: 0, length: 0)).text
            levels.append(text)
        }

        XCTAssertEqual(levels, ["# Title", "## Title", "### Title", "Title"])
    }

    func test_heading_onlyTouchesTheCurrentLine() {
        let result = apply(.heading, to: "first\nsecond\nthird", selecting: NSRange(location: 8, length: 0))

        XCTAssertEqual(result.text, "first\n# second\nthird")
    }

    func test_heading_keepsTheCaretOnTheSameWord() {
        let result = apply(.heading, to: "Title", selecting: NSRange(location: 3, length: 0))

        XCTAssertEqual(result.selection.location, 5)
    }

    func test_list_prefixesEverySelectedLine() {
        let result = apply(.list, to: "one\ntwo\nthree", selecting: NSRange(location: 0, length: 7))

        XCTAssertEqual(result.text, "- one\n- two\nthree")
    }

    func test_list_whenAllLinesAreItems_removesTheMarkers() {
        let result = apply(.list, to: "- one\n- two", selecting: NSRange(location: 0, length: 11))

        XCTAssertEqual(result.text, "one\ntwo")
    }

    func test_list_whenNothingSelected_startsAnItemOnTheCurrentLine() {
        let result = apply(.list, to: "idea", selecting: NSRange(location: 2, length: 0))

        XCTAssertEqual(result.text, "- idea")
        XCTAssertEqual(result.selection, NSRange(location: 4, length: 0))
    }

    func test_list_keepsTheNewlineAfterTheBlock() {
        let result = apply(.list, to: "one\ntwo\n", selecting: NSRange(location: 0, length: 3))

        XCTAssertEqual(result.text, "- one\ntwo\n")
    }

    func test_link_wrapsTheSelectionAndSelectsThePlaceholder() {
        let result = apply(.link, to: "see this page", selecting: NSRange(location: 4, length: 4))

        XCTAssertEqual(result.text, "see [this](url) page")
        XCTAssertEqual(selected(result), "url")
    }

    func test_link_whenNothingSelected_createsAnEmptyLabel() {
        let result = apply(.link, to: "", selecting: NSRange(location: 0, length: 0))

        XCTAssertEqual(result.text, "[](url)")
        XCTAssertEqual(selected(result), "url")
    }

    func test_edit_clampsASelectionPastTheEnd() {
        let result = apply(.bold, to: "ab", selecting: NSRange(location: 10, length: 4))

        XCTAssertEqual(result.text, "ab****")
    }
}
