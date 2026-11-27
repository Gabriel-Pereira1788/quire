// Checks the attributes the styler applies, and that it never rewrites the user's text.

import XCTest
@testable import QuireEditor

@MainActor
final class MarkdownStylerTests: XCTestCase {
    private func styled(_ text: String) -> NSTextStorage {
        let storage = NSTextStorage(string: text)
        MarkdownStyler.style(storage)
        return storage
    }

    private func font(_ storage: NSTextStorage, at index: Int) -> PlatformFont? {
        storage.attribute(.font, at: index, effectiveRange: nil) as? PlatformFont
    }

    private func color(_ storage: NSTextStorage, at index: Int) -> PlatformColor? {
        storage.attribute(.foregroundColor, at: index, effectiveRange: nil) as? PlatformColor
    }

    func test_style_neverChangesCharacters() {
        let text = "# Title\n\n**bold** _it_ `code` [a](https://x.y)\n- item\n> quote"

        XCTAssertEqual(styled(text).string, text)
    }

    func test_style_whenHeadingLevelOne_usesLargestHeadingFont() {
        XCTAssertEqual(font(styled("# Title"), at: 3)?.pointSize, EditorTheme.Fonts.h1.pointSize)
    }

    func test_style_whenHeadingLevelThree_usesSmallerHeadingFont() {
        XCTAssertEqual(font(styled("### Title"), at: 5)?.pointSize, EditorTheme.Fonts.h3.pointSize)
    }

    func test_style_whenHeading_dimsTheMarker() {
        XCTAssertEqual(color(styled("## Title"), at: 0), EditorTheme.Colors.syntax)
    }

    func test_style_whenBold_dimsDelimitersAndEmphasizesContent() {
        let storage = styled("**bold**")

        XCTAssertEqual(color(storage, at: 0), EditorTheme.Colors.syntax)
        XCTAssertEqual(color(storage, at: 3), EditorTheme.Colors.heading)
    }

    func test_style_whenBold_isNotAlsoItalic() {
        XCTAssertEqual(font(styled("**bold**"), at: 3)?.isItalic, false)
    }

    func test_style_whenSingleEmphasis_isItalic() {
        XCTAssertEqual(font(styled("an *idea* here"), at: 5)?.isItalic, true)
    }

    func test_style_whenInlineCode_usesCodeFont() {
        XCTAssertEqual(font(styled("a `code` b"), at: 4)?.pointSize, EditorTheme.Fonts.code.pointSize)
    }

    func test_style_whenLink_underlinesTheLabel() {
        let storage = styled("[label](https://x.y)")

        XCTAssertNotNil(storage.attribute(.underlineStyle, at: 2, effectiveRange: nil))
        XCTAssertEqual(color(storage, at: 2), EditorTheme.Colors.link)
    }

    func test_style_whenQuote_dimsTheMarkerOnly() {
        let storage = styled("> quoted")

        XCTAssertEqual(color(storage, at: 0), EditorTheme.Colors.syntax)
        XCTAssertEqual(color(storage, at: 4), EditorTheme.Colors.secondary)
    }

    func test_style_whenListItem_hangsTheMarkerInTheIndent() throws {
        let storage = styled("- item")

        let paragraph = try XCTUnwrap(storage.attribute(.paragraphStyle, at: 3, effectiveRange: nil) as? NSParagraphStyle)
        XCTAssertGreaterThan(paragraph.headIndent, 0)
        XCTAssertLessThan(paragraph.firstLineHeadIndent, paragraph.headIndent)
    }

    func test_style_whenPlainText_usesBodyFontAndProseColor() {
        let storage = styled("plain")

        XCTAssertEqual(font(storage, at: 0)?.pointSize, EditorTheme.Fonts.body.pointSize)
        XCTAssertEqual(color(storage, at: 0), EditorTheme.Colors.prose)
    }
}

@MainActor
final class EditorFontTests: XCTestCase {
    func test_serif_usesTheEmbeddedNewsreader() {
        let family = EditorTheme.Fonts.body.familyName ?? ""

        XCTAssertTrue(family.contains("Newsreader"), family)
    }

    func test_serif_italicVariantIsActuallyItalic() {
        XCTAssertTrue(PlatformFont.serif(20, italic: true).isItalic)
    }

    func test_serif_heavierWeightsLookHeavier() {
        let regular = PlatformFont.serif(24, weight: .regular)
        let semibold = PlatformFont.serif(24, weight: .semibold)

        XCTAssertNotEqual(regular.fontName, semibold.fontName)
    }

    func test_axisValue_mapsPlatformWeightsOntoTheFontAxis() {
        XCTAssertEqual(NewsreaderFont.axisValue(forWeight: PlatformFont.Weight.regular.rawValue), 400)
        XCTAssertEqual(NewsreaderFont.axisValue(forWeight: PlatformFont.Weight.medium.rawValue), 500)
        XCTAssertEqual(NewsreaderFont.axisValue(forWeight: PlatformFont.Weight.semibold.rawValue), 600)
        XCTAssertEqual(NewsreaderFont.axisValue(forWeight: PlatformFont.Weight.bold.rawValue), 700)
    }
}
