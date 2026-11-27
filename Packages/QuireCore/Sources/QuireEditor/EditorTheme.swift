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
        public static let proseSize: CGFloat = sizes.body
        public static let lineHeightMultiple: CGFloat = 1.4

        public static let body = PlatformFont.serif(sizes.body)
        public static let h1 = PlatformFont.serif(sizes.h1, weight: .medium)
        public static let h2 = PlatformFont.serif(sizes.h2, weight: .semibold)
        public static let h3 = PlatformFont.serif(sizes.body, weight: .semibold)
        public static let syntax = PlatformFont.mono(sizes.body - 5)
        public static let code = PlatformFont.mono(sizes.body - 4)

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

        private static var sizes: Sizes {
            #if canImport(UIKit)
            if UIDevice.current.userInterfaceIdiom == .pad { return Sizes(body: 21, h1: 34, h2: 24) }
            return Sizes(body: 19, h1: 30, h2: 23)
            #else
            return Sizes(body: 20, h1: 34, h2: 24)
            #endif
        }
    }
}
