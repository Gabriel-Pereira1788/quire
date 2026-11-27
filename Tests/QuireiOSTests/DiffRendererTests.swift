// The diff view marks removed words struck through and inserted words highlighted.

import UIKit
import XCTest
@testable import Quire

@MainActor
final class DiffRendererTests: XCTestCase {
    func test_render_keepsBothSidesOfTheChangeInOneString() {
        XCTAssertEqual(DiffRenderer.render(original: "a b", revised: "a c").string, "a bc")
    }

    func test_render_whenWordRemoved_strikesItThrough() {
        let text = DiffRenderer.render(original: "keep drop", revised: "keep ")

        let strike = text.attribute(.strikethroughStyle, at: 5, effectiveRange: nil)

        XCTAssertNotNil(strike)
        XCTAssertNil(text.attribute(.strikethroughStyle, at: 0, effectiveRange: nil))
    }

    func test_render_whenWordInserted_highlightsIt() {
        let text = DiffRenderer.render(original: "keep", revised: "keep new")

        let background = text.attribute(.backgroundColor, at: 5, effectiveRange: nil) as? UIColor

        XCTAssertEqual(background, Theme.Color.insertedFill)
    }

    func test_render_whenTextsMatch_addsNoHighlight() {
        let text = DiffRenderer.render(original: "same", revised: "same")

        XCTAssertNil(text.attribute(.backgroundColor, at: 0, effectiveRange: nil))
    }
}
