// The editor follows the system text size, from the smallest setting up to the accessibility sizes.

import QuireEditor
import UIKit
import XCTest

@MainActor
final class EditorScalingTests: XCTestCase {
    private func scaled(_ size: CGFloat, _ category: UIContentSizeCategory) -> CGFloat {
        EditorTheme.Fonts.scaledSize(size, traits: UITraitCollection(preferredContentSizeCategory: category))
    }

    func test_scaledSize_atTheDefaultSetting_keepsTheDesignSize() {
        XCTAssertEqual(scaled(19, .large), 19, accuracy: 0.01)
    }

    func test_scaledSize_growsWithAccessibilitySizes() {
        XCTAssertGreaterThan(scaled(19, .accessibilityExtraExtraExtraLarge), scaled(19, .extraExtraLarge))
        XCTAssertGreaterThan(scaled(19, .extraExtraLarge), scaled(19, .large))
    }

    func test_scaledSize_shrinksForTheSmallestSetting() {
        XCTAssertLessThan(scaled(19, .extraSmall), 19)
    }
}
