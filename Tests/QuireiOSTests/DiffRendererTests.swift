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

    func test_render_whenWordInserted_underlinesItSoColorIsNotTheOnlyCue() {
        let text = DiffRenderer.render(original: "keep", revised: "keep new")

        XCTAssertNotNil(text.attribute(.underlineStyle, at: 5, effectiveRange: nil))
    }

    func test_changeCount_countsRunsOfChangesNotWords() {
        XCTAssertEqual(DiffRenderer.changeCount(original: "keep one two end", revised: "keep uno end"), 1)
        XCTAssertEqual(DiffRenderer.changeCount(original: "a b c d", revised: "x b y d"), 2)
        XCTAssertEqual(DiffRenderer.changeCount(original: "same", revised: "same"), 0)
    }

    func test_render_whenTextsMatch_addsNoHighlight() {
        let text = DiffRenderer.render(original: "same", revised: "same")

        XCTAssertNil(text.attribute(.backgroundColor, at: 0, effectiveRange: nil))
    }
}

@MainActor
final class DiffSidesTests: XCTestCase {
    func test_renderSides_keepsEachSideReadableOnItsOwn() {
        let sides = DiffRenderer.renderSides(original: "keep old end", revised: "keep new end")

        XCTAssertEqual(sides.original.string, "keep old end")
        XCTAssertEqual(sides.proposal.string, "keep new end")
    }

    func test_renderSides_marksRemovalsOnTheOriginalOnly() {
        let sides = DiffRenderer.renderSides(original: "keep old", revised: "keep new")

        XCTAssertNotNil(sides.original.attribute(.strikethroughStyle, at: 5, effectiveRange: nil))
        XCTAssertNil(sides.proposal.attribute(.strikethroughStyle, at: 5, effectiveRange: nil))
    }

    func test_renderSides_marksInsertionsOnTheProposalOnly() {
        let sides = DiffRenderer.renderSides(original: "keep old", revised: "keep new")

        XCTAssertNotNil(sides.proposal.attribute(.underlineStyle, at: 5, effectiveRange: nil))
        XCTAssertNil(sides.original.attribute(.underlineStyle, at: 5, effectiveRange: nil))
    }

    func test_renderSides_writesUnchangedProposalTextInPencil() {
        let sides = DiffRenderer.renderSides(original: "keep old", revised: "keep new")

        XCTAssertEqual(sides.proposal.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor,
                       Theme.Color.pencil)
    }
}
