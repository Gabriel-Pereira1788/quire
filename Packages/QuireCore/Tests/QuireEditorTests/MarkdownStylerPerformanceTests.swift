// A trip wire, not a benchmark: `style(_:)` reruns on every keystroke over the whole
// document (see MarkdownStyler.swift), so an accidental O(n²) step in any one pass would
// show up first as typing lag. This catches that class of regression deterministically in
// CI, without XCTest's machine-calibrated performance baselines (those don't travel across
// CI runners). Instruments + the os_signpost intervals in MarkdownStyler answer "which pass
// grew"; this test only answers "did something grow".

import XCTest
@testable import QuireEditor

@MainActor
final class MarkdownStylerPerformanceTests: XCTestCase {
    /// Every rule the styler has, repeated enough to be representative of a long document:
    /// headings, bold, italic, code, links, lists and quotes all appear many times.
    private static let largeDocument: String = {
        let paragraph = """
        # Heading number worth repeating

        Some **bold** text and some _italic_ text, a `code span`, and a [link](https://example.com).

        - A list item that goes on a bit
        - Another list item

        > A quoted line worth keeping around


        """
        return String(repeating: paragraph, count: 400)
    }()

    func test_style_onALargeMixedDocument_staysUnderBudget() {
        // `MarkdownStyler`'s regexes are compiled lazily on first use and cached forever —
        // real in the app (first keystroke pays it once), but it would otherwise dominate
        // this single measurement and hide the per-call cost we actually want to guard.
        MarkdownStyler.style(NSTextStorage(string: "# warm up\n**up**"))

        let storage = NSTextStorage(string: Self.largeDocument)
        let clock = ContinuousClock()
        let elapsed = clock.measure { MarkdownStyler.style(storage) }

        // ~85k chars measures around 120ms after warm-up on CI hardware today; 1s leaves
        // roughly 8x headroom (enough that normal machine variance won't flake this) while
        // still failing hard the moment a pass stops being linear in the document length —
        // a real O(n²) step at this size would blow past a few seconds, not a few hundred ms.
        XCTAssertLessThan(elapsed, .seconds(1), "Styling a \(Self.largeDocument.count)-char " +
            "document took \(elapsed) — investigate for a performance regression.")
    }
}
