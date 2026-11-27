import SwiftUI
import XCTest
@testable import QuireDesignTokens

final class TokensTests: XCTestCase {
    private func luminance(_ hex: UInt32) -> Double {
        let channels = [(hex >> 16) & 0xFF, (hex >> 8) & 0xFF, hex & 0xFF].map { value -> Double in
            let normalized = Double(value) / 255
            return normalized <= 0.03928 ? normalized / 12.92 : pow((normalized + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    }

    private func contrast(_ foreground: UInt32, _ background: UInt32) -> Double {
        let (first, second) = (luminance(foreground), luminance(background))
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    private func ratios(_ foreground: ColorPair, on background: ColorPair) -> [Double] {
        [contrast(foreground.light, background.light), contrast(foreground.dark, background.dark)]
    }

    func test_colorHex_decodesChannelsInSRGB() {
        let resolved = Color(hex: 0xFF8000).resolve(in: EnvironmentValues())

        XCTAssertEqual(resolved.red, 1, accuracy: 0.001)
        XCTAssertEqual(resolved.green, 128.0 / 255, accuracy: 0.001)
        XCTAssertEqual(resolved.blue, 0, accuracy: 0.001)
        XCTAssertEqual(resolved.opacity, 1, accuracy: 0.001)
    }

    func test_bodyText_passesAAContrastOnPaperInBothThemes() {
        for foreground in [Palette.ink, Palette.ink2, Palette.accent, Palette.pencil, Palette.error] {
            for ratio in ratios(foreground, on: Palette.paper) {
                XCTAssertGreaterThanOrEqual(ratio, 4.5)
            }
        }
    }

    func test_markdownMarks_stayDecorativeButReadable() {
        for ratio in ratios(Palette.mark, on: Palette.paper) {
            XCTAssertGreaterThanOrEqual(ratio, 3)
        }
    }

    func test_semanticPairs_passAAOnTheirOwnFill() {
        let pairs = [(Palette.newIdea, Palette.newIdeaFill), (Palette.removed, Palette.removedFill),
                     (Palette.inserted, Palette.insertedFill), (Palette.onAccent, Palette.accent)]
        for (foreground, fill) in pairs {
            for ratio in ratios(foreground, on: fill) {
                XCTAssertGreaterThanOrEqual(ratio, 4.5)
            }
        }
    }

    func test_inkOnSelection_staysReadable() {
        for ratio in ratios(Palette.ink, on: Palette.selection) {
            XCTAssertGreaterThanOrEqual(ratio, 4.5)
        }
    }

    func test_lightAndDarkPalettesDiffer() {
        XCTAssertNotEqual(Palette.paper.light, Palette.paper.dark)
        XCTAssertNotEqual(Palette.ink.light, Palette.ink.dark)
    }

    func test_spaceScale_isStrictlyIncreasing() {
        let scale = [Q.Space.xxs, Q.Space.xs, Q.Space.s, Q.Space.m, Q.Space.l, Q.Space.xl,
                     Q.Space.xxl, Q.Space.xxxl, Q.Space.page, Q.Space.pageTop]

        XCTAssertEqual(scale, scale.sorted())
        XCTAssertEqual(Set(scale).count, scale.count)
    }

    func test_panelSizes_keepMinIdealMaxOrdered() {
        XCTAssertLessThan(Q.Size.sidebarMin, Q.Size.sidebarIdeal)
        XCTAssertLessThan(Q.Size.sidebarIdeal, Q.Size.sidebarMax)
        XCTAssertLessThan(Q.Size.assistantMin, Q.Size.assistantIdeal)
        XCTAssertLessThan(Q.Size.assistantIdeal, Q.Size.assistantMax)
    }
}
