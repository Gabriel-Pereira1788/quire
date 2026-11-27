import SwiftUI
import XCTest
@testable import QuireDesignTokens

final class TokensTests: XCTestCase {
    private struct Channels {
        let red: Float
        let green: Float
        let blue: Float
        let alpha: Float
    }

    private func components(of color: Color) -> Channels {
        let resolved = color.resolve(in: EnvironmentValues())
        return Channels(red: resolved.red, green: resolved.green, blue: resolved.blue, alpha: resolved.opacity)
    }

    func test_colorHex_decodesChannelsInSRGB() {
        let value = components(of: Color(hex: 0xFF8000))

        XCTAssertEqual(value.red, 1, accuracy: 0.001)
        XCTAssertEqual(value.green, 128.0 / 255, accuracy: 0.001)
        XCTAssertEqual(value.blue, 0, accuracy: 0.001)
        XCTAssertEqual(value.alpha, 1, accuracy: 0.001)
    }

    func test_colorHex_whenAlphaGiven_appliesOpacity() {
        XCTAssertEqual(components(of: Color(hex: 0x000000, alpha: 0.2)).alpha, 0.2, accuracy: 0.001)
    }

    func test_insertedFill_usesAccentAtTwentyPercent() {
        let fill = components(of: Q.Color.insertedFill)
        let accent = components(of: Color(hex: Palette.accent))

        XCTAssertEqual(fill.red, accent.red, accuracy: 0.001)
        XCTAssertEqual(fill.alpha, 0.20, accuracy: 0.001)
    }

    func test_spaceScale_isStrictlyIncreasing() {
        let scale = [Q.Space.xxs, Q.Space.xs, Q.Space.s, Q.Space.m, Q.Space.l, Q.Space.xl, Q.Space.xxl, Q.Space.xxxl, Q.Space.page, Q.Space.pageTop]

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
