// Colors and fonts of the writing surface: ink on paper, marks dimmed, sizes per device.

import QuireDesignTokens
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

public enum EditorTheme {
    @MainActor public enum Colors {
        public static let canvas = PlatformColor(Palette.paper)
        public static let prose = PlatformColor(Palette.ink)
        public static let heading = PlatformColor(Palette.ink)
        public static let syntax = PlatformColor(Palette.mark)
        public static let secondary = PlatformColor(Palette.ink2)
        public static let link = PlatformColor(Palette.accent)
        public static let selection = PlatformColor(Palette.selection)
        public static let insertionPoint = PlatformColor(Palette.accent)
        public static let codeFill = PlatformColor(Palette.fill)
    }

    @MainActor public enum Fonts {
        public static let lineHeightMultiple: CGFloat = 1.4

        public static var proseSize: CGFloat { sizes.body }
        public static var body: PlatformFont { PlatformFont.serif(sizes.body) }
        public static var h1: PlatformFont { PlatformFont.serif(sizes.h1, weight: .medium) }
        public static var h2: PlatformFont { PlatformFont.serif(sizes.h2, weight: .semibold) }
        public static var h3: PlatformFont { PlatformFont.serif(sizes.body, weight: .semibold) }
        public static var syntax: PlatformFont { PlatformFont.mono(sizes.body - 5) }
        public static var code: PlatformFont { PlatformFont.mono(sizes.body - 4) }

        /// A design size scaled by the user's text-size setting (macOS has none, so it returns the size).
        public static func scaledSize(_ size: CGFloat, traits: PlatformTraits? = nil) -> CGFloat {
            #if canImport(UIKit)
            UIFontMetrics(forTextStyle: .body).scaledValue(for: size, compatibleWith: traits)
            #else
            size
            #endif
        }

        public static func serif(
            _ size: CGFloat, weight: PlatformFont.Weight = .regular, italic: Bool = false
        ) -> PlatformFont {
            PlatformFont.serif(size, weight: weight, italic: italic)
        }

        public static func mono(_ size: CGFloat) -> PlatformFont { PlatformFont.mono(size) }

        private struct Sizes {
            let body: CGFloat
            let h1: CGFloat
            let h2: CGFloat
        }

        private static func scaled(_ sizes: Sizes) -> Sizes {
            Sizes(body: scaledSize(sizes.body), h1: scaledSize(sizes.h1), h2: scaledSize(sizes.h2))
        }

        private static var sizes: Sizes {
            #if canImport(UIKit)
            if UIDevice.current.userInterfaceIdiom == .pad { return scaled(Sizes(body: 21, h1: 34, h2: 24)) }
            return scaled(Sizes(body: 19, h1: 30, h2: 23))
            #else
            return Sizes(body: 20, h1: 34, h2: 24)
            #endif
        }
    }
}
