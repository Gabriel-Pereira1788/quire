import SwiftUI
import AppKit

// MARK: - Quire design tokens
// Semantic tokens only. Views never use raw hex values or magic numbers;
// they reference these. Values mirror the "Design system" artboard.

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

/// Raw palette — referenced only by `Q.Color`, never by views.
private enum Palette {
    static let canvas: UInt32 = 0x151517
    static let sidebar: UInt32 = 0x1B1B1E
    static let assistant: UInt32 = 0x19191C
    static let field: UInt32 = 0x141416
    static let raised: UInt32 = 0x232327
    static let menu: UInt32 = 0x202024
    static let hover: UInt32 = 0x26262B
    static let rowSelected: UInt32 = 0x2A2B33

    static let textPrimary: UInt32 = 0xE8E6E3
    static let textProse: UInt32 = 0xDEDCD8
    static let textHeading: UInt32 = 0xF0EEEA
    static let textSecondary: UInt32 = 0xA3A1A8
    static let textTertiary: UInt32 = 0x8A8890
    static let textSyntax: UInt32 = 0x5E5C63

    static let border: UInt32 = 0x2A2A2F
    static let borderSubtle: UInt32 = 0x222226
    static let borderStrong: UInt32 = 0x34343A

    static let accent: UInt32 = 0x8FA7E8
    static let accentHover: UInt32 = 0xA3B7EE
    static let accentText: UInt32 = 0xA9BCEF
    static let onAccent: UInt32 = 0x0F1220

    static let insertedText: UInt32 = 0xC4D1F4
    static let removed: UInt32 = 0xE08A60
    static let removedText: UInt32 = 0xF0B494
    static let notice: UInt32 = 0xE2B97A
    static let noticeBorder: UInt32 = 0x4A3F2E
    static let noticeFill: UInt32 = 0x221E18
    static let danger: UInt32 = 0xC4553F
    static let dangerText: UInt32 = 0xF0A58F
    static let dangerFill: UInt32 = 0x241816
    static let dangerBorder: UInt32 = 0x5A3329
}

enum Q {
    enum Color {
        static let canvas = SwiftUI.Color(hex: Palette.canvas)
        static let sidebar = SwiftUI.Color(hex: Palette.sidebar)
        static let assistant = SwiftUI.Color(hex: Palette.assistant)
        static let field = SwiftUI.Color(hex: Palette.field)
        static let raised = SwiftUI.Color(hex: Palette.raised)
        static let menu = SwiftUI.Color(hex: Palette.menu)
        static let hover = SwiftUI.Color(hex: Palette.hover)
        static let rowSelected = SwiftUI.Color(hex: Palette.rowSelected)

        static let textPrimary = SwiftUI.Color(hex: Palette.textPrimary)
        static let textProse = SwiftUI.Color(hex: Palette.textProse)
        static let textHeading = SwiftUI.Color(hex: Palette.textHeading)
        static let textSecondary = SwiftUI.Color(hex: Palette.textSecondary)
        static let textTertiary = SwiftUI.Color(hex: Palette.textTertiary)

        static let border = SwiftUI.Color(hex: Palette.border)
        static let borderSubtle = SwiftUI.Color(hex: Palette.borderSubtle)
        static let borderStrong = SwiftUI.Color(hex: Palette.borderStrong)

        static let accent = SwiftUI.Color(hex: Palette.accent)
        static let accentHover = SwiftUI.Color(hex: Palette.accentHover)
        static let accentText = SwiftUI.Color(hex: Palette.accentText)
        static let onAccent = SwiftUI.Color(hex: Palette.onAccent)

        static let insertedText = SwiftUI.Color(hex: Palette.insertedText)
        static let insertedFill = SwiftUI.Color(hex: Palette.accent, alpha: 0.20)
        static let removedText = SwiftUI.Color(hex: Palette.removedText)
        static let removedFill = SwiftUI.Color(hex: Palette.removed, alpha: 0.18)

        static let notice = SwiftUI.Color(hex: Palette.notice)
        static let noticeBorder = SwiftUI.Color(hex: Palette.noticeBorder)
        static let noticeFill = SwiftUI.Color(hex: Palette.noticeFill)
        static let danger = SwiftUI.Color(hex: Palette.danger)
        static let dangerText = SwiftUI.Color(hex: Palette.dangerText)
        static let dangerFill = SwiftUI.Color(hex: Palette.dangerFill)
        static let dangerBorder = SwiftUI.Color(hex: Palette.dangerBorder)
    }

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

    enum Space {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 6
        static let m: CGFloat = 8
        static let l: CGFloat = 12
        static let xl: CGFloat = 16
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
        static let page: CGFloat = 48
        static let pageTop: CGFloat = 56
    }

    enum Radius {
        static let xs: CGFloat = 3
        static let sm: CGFloat = 4
        static let md: CGFloat = 6
        static let lg: CGFloat = 8
        static let xl: CGFloat = 10
        static let xxl: CGFloat = 12
    }

    enum Size {
        static let control: CGFloat = 28
        static let controlSmall: CGFloat = 24
        static let toolbar: CGFloat = 52
        static let sidebarMin: CGFloat = 220
        static let sidebarIdeal: CGFloat = 260
        static let sidebarMax: CGFloat = 320
        static let assistantMin: CGFloat = 300
        static let assistantIdeal: CGFloat = 360
        static let assistantMax: CGFloat = 440
        static let measure: CGFloat = 660   // ≈ 68ch at prose.body
        static let hairline: CGFloat = 1
    }

    enum Motion {
        static let panel = Animation.easeOut(duration: 0.22)
        static let quick = Animation.easeOut(duration: 0.12)
    }

    // MARK: Typography
    // Native build uses SF Pro (UI), New York (prose) and SF Mono (syntax).
    enum Font {
        static let title = SwiftUI.Font.system(size: 15, weight: .semibold)
        static let body = SwiftUI.Font.system(size: 13)
        static let bodyStrong = SwiftUI.Font.system(size: 13, weight: .medium)
        static let caption = SwiftUI.Font.system(size: 12)
        static let label = SwiftUI.Font.system(size: 11, weight: .medium)
        static let mono = SwiftUI.Font.system(size: 11, design: .monospaced)
        static let proseQuote = SwiftUI.Font.system(size: 14, design: .serif).italic()
        static let proseSmall = SwiftUI.Font.system(size: 14.5, design: .serif)
        static let proseTitle = SwiftUI.Font.system(size: 36, weight: .medium, design: .serif)
        static let proseHeadline = SwiftUI.Font.system(size: 17.5, design: .serif)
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
