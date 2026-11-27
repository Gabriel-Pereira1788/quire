// Maps the shared design tokens to UIKit: dynamic light/dark colors and Dynamic Type fonts.

import QuireDesignTokens
import UIKit

@MainActor
enum Theme {
    enum Color {
        static let paper = UIColor(Palette.paper)
        static let surface = UIColor(Palette.surface)
        static let card = UIColor(Palette.card)
        static let hairline = UIColor(Palette.hairline)
        static let ink = UIColor(Palette.ink)
        static let ink2 = UIColor(Palette.ink2)
        static let mark = UIColor(Palette.mark)
        static let accent = UIColor(Palette.accent)
        static let onAccent = UIColor(Palette.onAccent)
        static let pencil = UIColor(Palette.pencil)
        static let newIdea = UIColor(Palette.newIdea)
        static let newIdeaFill = UIColor(Palette.newIdeaFill)
        static let noticeFill = UIColor(Palette.noticeFill)
        static let noticeBorder = UIColor(Palette.noticeBorder)
        static let fill = UIColor(Palette.fill)
        static let userBubble = UIColor(Palette.userBubble)
        static let fieldBorder = UIColor(Palette.fieldBorder)
        static let error = UIColor(Palette.error)
        static let removed = UIColor(Palette.removed)
        static let removedFill = UIColor(Palette.removedFill)
        static let inserted = UIColor(Palette.inserted)
        static let insertedFill = UIColor(Palette.insertedFill)
    }

    enum Font {
        static let largeTitle = scaled(32, weight: .semibold, style: .largeTitle)
        static let title = scaled(17, weight: .semibold, style: .headline)
        static let body = scaled(16, style: .body)
        static let bodyStrong = scaled(16, weight: .medium, style: .body)
        static let voice = scaled(15, style: .subheadline)
        static let note = scaled(13, style: .footnote)
        static let caption = scaled(12, style: .caption1)
        static let label = scaled(12, weight: .semibold, style: .caption1)
        static let button = scaled(17, weight: .semibold, style: .headline)
        static let serifTitle = serif(19, weight: .medium, style: .headline)
        static let serifProposal = serif(17, weight: .regular, style: .body)
        static let serifDiff = serif(19, weight: .regular, style: .body)

        private static func scaled(_ size: CGFloat, weight: UIFont.Weight = .regular,
                                   style: UIFont.TextStyle) -> UIFont {
            UIFontMetrics(forTextStyle: style).scaledFont(for: .systemFont(ofSize: size, weight: weight))
        }

        private static func serif(_ size: CGFloat, weight: UIFont.Weight, style: UIFont.TextStyle) -> UIFont {
            let base = UIFont.systemFont(ofSize: size, weight: weight)
            let descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
            return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
        }
    }

    static func applyChrome() {
        let bar = UINavigationBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = Color.paper
        bar.shadowColor = Color.hairline
        bar.titleTextAttributes = [.foregroundColor: Color.ink, .font: Font.title]
        let scrollEdge = UINavigationBarAppearance()
        scrollEdge.configureWithTransparentBackground()
        scrollEdge.titleTextAttributes = bar.titleTextAttributes
        scrollEdge.largeTitleTextAttributes = [.foregroundColor: Color.ink, .font: Font.largeTitle]
        UINavigationBar.appearance().standardAppearance = bar
        UINavigationBar.appearance().scrollEdgeAppearance = scrollEdge
        UINavigationBar.appearance().tintColor = Color.accent
        let toolbar = UIToolbarAppearance()
        toolbar.configureWithOpaqueBackground()
        toolbar.backgroundColor = Color.paper
        toolbar.shadowColor = Color.hairline
        UIToolbar.appearance().standardAppearance = toolbar
        UIToolbar.appearance().scrollEdgeAppearance = toolbar
    }
}
