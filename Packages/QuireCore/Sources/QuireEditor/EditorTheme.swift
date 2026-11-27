// Colors and fonts the editor's text system uses, built from the shared design tokens.

import QuireDesignTokens
import SwiftUI

public enum EditorTheme {
    @MainActor public enum Colors {
        public static let canvas = PlatformColor(Color(hex: Palette.canvas))
        public static let prose = PlatformColor(Color(hex: Palette.textProse))
        public static let heading = PlatformColor(Color(hex: Palette.textHeading))
        public static let syntax = PlatformColor(Color(hex: Palette.textSyntax))
        public static let secondary = PlatformColor(Color(hex: Palette.textSecondary))
        public static let link = PlatformColor(Color(hex: Palette.accentText))
        public static let selection = PlatformColor(Color(hex: Palette.accent, alpha: 0.24))
        public static let insertionPoint = PlatformColor(Color(hex: Palette.accent))
        public static let codeFill = PlatformColor(Color(hex: Palette.borderSubtle))
    }

    @MainActor public enum Fonts {
        #if canImport(UIKit)
        public static let proseSize: CGFloat = 18
        #else
        public static let proseSize: CGFloat = 19
        #endif
        public static let lineHeightMultiple: CGFloat = 1.42

        public static let body = PlatformFont.serif(proseSize)
        public static let h1 = PlatformFont.serif(30, weight: .medium)
        public static let h2 = PlatformFont.serif(23, weight: .semibold)
        public static let h3 = PlatformFont.serif(19, weight: .semibold)
        public static let syntax = PlatformFont.mono(14)
        public static let code = PlatformFont.mono(15)

        public static func serif(
            _ size: CGFloat, weight: PlatformFont.Weight = .regular, italic: Bool = false
        ) -> PlatformFont {
            PlatformFont.serif(size, weight: weight, italic: italic)
        }

        public static func mono(_ size: CGFloat) -> PlatformFont { PlatformFont.mono(size) }
    }
}
