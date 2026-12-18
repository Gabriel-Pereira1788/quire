// swiftlint:disable identifier_name type_name
// Why: t-shirt scale names (xs…xl) and the `Q` namespace are the design system's public vocabulary.

// Semantic tokens only. Views never use raw hex values or magic numbers; they reference these.

import SwiftUI

extension SwiftUI.Color {
    public init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

public enum Q {
    public enum Color {
        public static let paper = SwiftUI.Color(Palette.paper)
        public static let surface = SwiftUI.Color(Palette.surface)
        public static let card = SwiftUI.Color(Palette.card)
        public static let hairline = SwiftUI.Color(Palette.hairline)
        public static let ink = SwiftUI.Color(Palette.ink)
        public static let ink2 = SwiftUI.Color(Palette.ink2)
        public static let mark = SwiftUI.Color(Palette.mark)
        public static let pencil = SwiftUI.Color(Palette.pencil)
        public static let newIdea = SwiftUI.Color(Palette.newIdea)
        public static let newIdeaFill = SwiftUI.Color(Palette.newIdeaFill)
        public static let error = SwiftUI.Color(Palette.error)
        public static let selection = SwiftUI.Color(Palette.selection)
        public static let fill = SwiftUI.Color(Palette.fill)
        public static let userBubble = SwiftUI.Color(Palette.userBubble)

        public static let sidebar = SwiftUI.Color(Palette.sidebar)
        public static let searchFill = SwiftUI.Color(Palette.searchFill)
        public static let canvas = paper
        public static let assistant = surface
        public static let field = card
        public static let raised = card
        public static let menu = surface
        public static let hover = fill
        public static let rowSelected = SwiftUI.Color(Palette.rowSelected)

        public static let textPrimary = ink
        public static let textProse = ink
        public static let textHeading = ink
        public static let textSecondary = ink2
        public static let textTertiary = ink2

        public static let border = hairline
        public static let borderSubtle = hairline
        public static let borderStrong = SwiftUI.Color(Palette.fieldBorder)

        public static let accent = SwiftUI.Color(Palette.accent)
        public static let accentHover = SwiftUI.Color(Palette.accentHover)
        public static let accentText = accent
        public static let onAccent = SwiftUI.Color(Palette.onAccent)

        public static let insertedText = SwiftUI.Color(Palette.inserted)
        public static let insertedFill = SwiftUI.Color(Palette.insertedFill)
        public static let removedText = SwiftUI.Color(Palette.removed)
        public static let removedFill = SwiftUI.Color(Palette.removedFill)

        public static let notice = newIdea
        public static let noticeBorder = SwiftUI.Color(Palette.noticeBorder)
        public static let noticeFill = SwiftUI.Color(Palette.noticeFill)
        public static let danger = error
        public static let available = SwiftUI.Color(Palette.available)
        public static let claude = SwiftUI.Color(Palette.claude)
        public static let dangerText = error
        public static let dangerFill = SwiftUI.Color(Palette.errorFill)
        public static let dangerBorder = SwiftUI.Color(Palette.errorBorder)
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
        public static let button: CGFloat = 13
        public static let sheet: CGFloat = 16
        public static let field: CGFloat = 22
    }

    public enum Size {
        public static let control: CGFloat = 28
        public static let controlSmall: CGFloat = 24
        public static let toolbar: CGFloat = 52
        public static let sidebarMin: CGFloat = 220
        public static let sidebarIdeal: CGFloat = 250
        public static let sidebarMax: CGFloat = 320
        public static let assistantMin: CGFloat = 300
        public static let assistantIdeal: CGFloat = 340
        public static let assistantWide: CGFloat = 560
        public static let assistantMax: CGFloat = 720
        public static let mainMin: CGFloat = 380
        public static let measure: CGFloat = 640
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
