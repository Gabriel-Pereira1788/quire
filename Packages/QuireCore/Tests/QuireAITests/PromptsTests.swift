import XCTest
@testable import QuireAI

final class PromptsTests: XCTestCase {
    func test_parseRevision_whenWellFormed_returnsTextIntentAndNotes() {
        let response = "<revision>New text.</revision>\n<intent>reorders</intent>\n<notes>\n- Moved evidence first\n- Cut filler\n</notes>"

        let revision = Prompts.parseRevision(response)

        XCTAssertEqual(revision?.text, "New text.")
        XCTAssertEqual(revision?.intent, .reorders)
        XCTAssertEqual(revision?.notes, ["Moved evidence first", "Cut filler"])
    }

    func test_parseRevision_whenRevisionMissing_returnsNil() {
        XCTAssertNil(Prompts.parseRevision("Sorry, I can't."))
    }

    func test_parseRevision_whenRevisionEmpty_returnsNil() {
        XCTAssertNil(Prompts.parseRevision("<revision>  </revision>"))
    }

    func test_parseRevision_whenIntentMissing_defaultsToImproves() {
        XCTAssertEqual(Prompts.parseRevision("<revision>Text</revision>")?.intent, .improves)
    }

    func test_extract_whenTagHasAttributes_returnsTrimmedContent() {
        XCTAssertEqual(Prompts.extract("document", from: "<document title=\"T\">\n body \n</document>"), "body")
    }

    func test_extract_whenClosingTagMissing_returnsNil() {
        XCTAssertNil(Prompts.extract("passage", from: "<passage>open"))
    }

    func test_documentContext_whenBodyExceedsLimit_truncatesWithMarker() {
        let context = Prompts.documentContext(title: "T", body: String(repeating: "a", count: 50), limit: 10)

        XCTAssertEqual(context, "<document title=\"T\">\n" + String(repeating: "a", count: 10) + "\n[…truncated]\n</document>")
    }

    func test_chat_whenQuoteGiven_includesSelectedPassageBeforeQuestion() {
        let prompt = Prompts.chat(question: "Why?", quote: "the quote", title: "T", body: "B")

        XCTAssertTrue(prompt.contains("<selected_passage>\nthe quote\n</selected_passage>"))
        XCTAssertTrue(prompt.hasSuffix("\n\nWhy?"))
    }

    func test_chat_whenNoQuote_omitsSelectedPassage() {
        XCTAssertFalse(Prompts.chat(question: "Why?", quote: nil, title: "T", body: "B").contains("selected_passage"))
    }
}
