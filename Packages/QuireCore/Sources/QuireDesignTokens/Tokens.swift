// swiftlint:disable identifier_name type_name
// Why: t-shirt scale names (xs…xl) and the `Q` namespace are the design system's public vocabulary.
import SwiftUI

// MARK: - Quire design tokens
// Semantic tokens only. Views never use raw hex values or magic numbers;
// they reference these. Values mirror the "Design system" artboard.

extension SwiftUI.Color {
    public init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// Raw palette. Views use `Q.Color`; only platform bridges (e.g. AppKit text colors) read it directly.
public enum Palette {
    public static let canvas: UInt32 = 0x151517
    public static let sidebar: UInt32 = 0x1B1B1E
    public static let assistant: UInt32 = 0x19191C
    public static let field: UInt32 = 0x141416
    public static let raised: UInt32 = 0x232327
    public static let menu: UInt32 = 0x202024
    public static let hover: UInt32 = 0x26262B
    public static let rowSelected: UInt32 = 0x2A2B33

    public static let textPrimary: UInt32 = 0xE8E6E3
    public static let textProse: UInt32 = 0xDEDCD8
    public static let textHeading: UInt32 = 0xF0EEEA
    public static let textSecondary: UInt32 = 0xA3A1A8
    public static let textTertiary: UInt32 = 0x8A8890
    public static let textSyntax: UInt32 = 0x5E5C63

    public static let border: UInt32 = 0x2A2A2F
    public static let borderSubtle: UInt32 = 0x222226
    public static let borderStrong: UInt32 = 0x34343A

    public static let accent: UInt32 = 0x8FA7E8
    public static let accentHover: UInt32 = 0xA3B7EE
    public static let accentText: UInt32 = 0xA9BCEF
    public static let onAccent: UInt32 = 0x0F1220

    public static let insertedText: UInt32 = 0xC4D1F4
    public static let removed: UInt32 = 0xE08A60
    public static let removedText: UInt32 = 0xF0B494
    public static let notice: UInt32 = 0xE2B97A
    public static let noticeBorder: UInt32 = 0x4A3F2E
    public static let noticeFill: UInt32 = 0x221E18
    public static let danger: UInt32 = 0xC4553F
    public static let dangerText: UInt32 = 0xF0A58F
    public static let dangerFill: UInt32 = 0x241816
    public static let dangerBorder: UInt32 = 0x5A3329
}

public enum Q {
    public enum Color {
        public static let canvas = SwiftUI.Color(hex: Palette.canvas)
        public static let sidebar = SwiftUI.Color(hex: Palette.sidebar)
        public static let assistant = SwiftUI.Color(hex: Palette.assistant)
        public static let field = SwiftUI.Color(hex: Palette.field)
        public static let raised = SwiftUI.Color(hex: Palette.raised)
        public static let menu = SwiftUI.Color(hex: Palette.menu)
        public static let hover = SwiftUI.Color(hex: Palette.hover)
        public static let rowSelected = SwiftUI.Color(hex: Palette.rowSelected)

        public static let textPrimary = SwiftUI.Color(hex: Palette.textPrimary)
        public static let textProse = SwiftUI.Color(hex: Palette.textProse)
        public static let textHeading = SwiftUI.Color(hex: Palette.textHeading)
        public static let textSecondary = SwiftUI.Color(hex: Palette.textSecondary)
        public static let textTertiary = SwiftUI.Color(hex: Palette.textTertiary)

        public static let border = SwiftUI.Color(hex: Palette.border)
        public static let borderSubtle = SwiftUI.Color(hex: Palette.borderSubtle)
        public static let borderStrong = SwiftUI.Color(hex: Palette.borderStrong)

        public static let accent = SwiftUI.Color(hex: Palette.accent)
        public static let accentHover = SwiftUI.Color(hex: Palette.accentHover)
        public static let accentText = SwiftUI.Color(hex: Palette.accentText)
        public static let onAccent = SwiftUI.Color(hex: Palette.onAccent)

        public static let insertedText = SwiftUI.Color(hex: Palette.insertedText)
        public static let insertedFill = SwiftUI.Color(hex: Palette.accent, alpha: 0.20)
        public static let removedText = SwiftUI.Color(hex: Palette.removedText)
        public static let removedFill = SwiftUI.Color(hex: Palette.removed, alpha: 0.18)

        public static let notice = SwiftUI.Color(hex: Palette.notice)
        public static let noticeBorder = SwiftUI.Color(hex: Palette.noticeBorder)
        public static let noticeFill = SwiftUI.Color(hex: Palette.noticeFill)
        public static let danger = SwiftUI.Color(hex: Palette.danger)
        public static let dangerText = SwiftUI.Color(hex: Palette.dangerText)
        public static let dangerFill = SwiftUI.Color(hex: Palette.dangerFill)
        public static let dangerBorder = SwiftUI.Color(hex: Palette.dangerBorder)
    }

    public enum Space {
        public static let xxs: CGFloat = 2
        public static let xs: CGFloat = 4
        public static let s: CGFloat = 6
        public static let m: CGFloat = 8
        public static let l: CGFloat = 12
        public static let xl: CGFloat = 16
        public static let xxl: CGFloat = 24
        public static let xxxl: CGFloat = 32
        public static let page: CGFloat = 48
        public static let pageTop: CGFloat = 56
    }

    public enum Radius {
        public static let xs: CGFloat = 3
        public static let sm: CGFloat = 4
        public static let md: CGFloat = 6
        public static let lg: CGFloat = 8
        public static let xl: CGFloat = 10
        public static let xxl: CGFloat = 12
    }

    public enum Size {
        public static let control: CGFloat = 28
        public static let controlSmall: CGFloat = 24
        public static let toolbar: CGFloat = 52
        public static let sidebarMin: CGFloat = 220
        public static let sidebarIdeal: CGFloat = 260
        public static let sidebarMax: CGFloat = 320
        public static let assistantMin: CGFloat = 300
        public static let assistantIdeal: CGFloat = 360
        public static let assistantMax: CGFloat = 440
        public static let measure: CGFloat = 660   // ≈ 68ch at prose.body
        public static let hairline: CGFloat = 1
    }

    public enum Motion {
        public static let panel = Animation.easeOut(duration: 0.22)
        public static let quick = Animation.easeOut(duration: 0.12)
    }

    // MARK: Typography
    // Native build uses SF Pro (UI), New York (prose) and SF Mono (syntax).
    public enum Font {
        public static let title = SwiftUI.Font.system(size: 15, weight: .semibold)
        public static let body = SwiftUI.Font.system(size: 13)
        public static let bodyStrong = SwiftUI.Font.system(size: 13, weight: .medium)
        public static let caption = SwiftUI.Font.system(size: 12)
        public static let label = SwiftUI.Font.system(size: 11, weight: .medium)
        public static let mono = SwiftUI.Font.system(size: 11, design: .monospaced)
        public static let proseQuote = SwiftUI.Font.system(size: 14, design: .serif).italic()
        public static let proseSmall = SwiftUI.Font.system(size: 14.5, design: .serif)
        public static let proseTitle = SwiftUI.Font.system(size: 36, weight: .medium, design: .serif)
        public static let proseHeadline = SwiftUI.Font.system(size: 17.5, design: .serif)
    }
}

// swiftlint:enable identifier_name type_name
