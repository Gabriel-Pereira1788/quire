import AppKit
import QuireDesignTokens
import SwiftUI

// AppKit-only tokens for the NSTextView editor. Platform-neutral tokens live in QuireDesignTokens.

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

extension Q {
    /// AppKit colors used by the NSTextView editor.
    @MainActor enum NSColors {
        static let canvas = NSColor(hex: Palette.canvas)
        static let prose = NSColor(hex: Palette.textProse)
        static let heading = NSColor(hex: Palette.textHeading)
        static let syntax = NSColor(hex: Palette.textSyntax)
        static let secondary = NSColor(hex: Palette.textSecondary)
        static let link = NSColor(hex: Palette.accentText)
        static let selection = NSColor(hex: Palette.accent, alpha: 0.24)
        static let insertionPoint = NSColor(hex: Palette.accent)
        static let codeFill = NSColor(hex: Palette.borderSubtle)
    }

    @MainActor enum NSFonts {
        static let proseSize: CGFloat = 19
        static let lineHeightMultiple: CGFloat = 1.42 // with paragraph spacing ≈ 1.62 visual

        static func serif(_ size: CGFloat, weight: NSFont.Weight = .regular, italic: Bool = false) -> NSFont {
            var desc = NSFont.systemFont(ofSize: size, weight: weight).fontDescriptor
            if let serif = desc.withDesign(.serif) { desc = serif }
            if italic { desc = desc.withSymbolicTraits(.italic) }
            return NSFont(descriptor: desc, size: size) ?? NSFont.systemFont(ofSize: size, weight: weight)
        }

        static func mono(_ size: CGFloat) -> NSFont {
            NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        }

        static let body = serif(proseSize)
        static let h1 = serif(30, weight: .medium)
        static let h2 = serif(23, weight: .semibold)
        static let h3 = serif(19, weight: .semibold)
        static let syntax = mono(14)
        static let code = mono(15)
    }
}
