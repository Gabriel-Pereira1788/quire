// Maps the shared design tokens to UIKit colors and Dynamic Type fonts.

import QuireDesignTokens
import SwiftUI
import UIKit

@MainActor
enum Theme {
    enum Color {
        static let canvas = UIColor(Q.Color.canvas)
        static let sidebar = UIColor(Q.Color.sidebar)
        static let raised = UIColor(Q.Color.raised)
        static let field = UIColor(Q.Color.field)
        static let menu = UIColor(Q.Color.menu)
        static let border = UIColor(Q.Color.border)
        static let textPrimary = UIColor(Q.Color.textPrimary)
        static let textSecondary = UIColor(Q.Color.textSecondary)
        static let textTertiary = UIColor(Q.Color.textTertiary)
        static let accent = UIColor(Q.Color.accent)
        static let accentText = UIColor(Q.Color.accentText)
        static let onAccent = UIColor(Q.Color.onAccent)
        static let notice = UIColor(Q.Color.notice)
        static let noticeFill = UIColor(Q.Color.noticeFill)
        static let danger = UIColor(Q.Color.dangerText)
        static let insertedText = UIColor(Q.Color.insertedText)
        static let insertedFill = UIColor(Q.Color.insertedFill)
        static let removedText = UIColor(Q.Color.removedText)
        static let removedFill = UIColor(Q.Color.removedFill)
    }

    enum Font {
        static let title = scaled(17, weight: .semibold, style: .headline)
        static let body = scaled(16, style: .body)
        static let bodyStrong = scaled(16, weight: .medium, style: .body)
        static let caption = scaled(13, style: .caption1)
        static let label = scaled(12, weight: .medium, style: .caption2)
        static let serif = UIFont.preferredFont(forTextStyle: .body).withSerifDesign()

        private static func scaled(_ size: CGFloat, weight: UIFont.Weight = .regular,
                                   style: UIFont.TextStyle) -> UIFont {
            UIFontMetrics(forTextStyle: style).scaledFont(for: .systemFont(ofSize: size, weight: weight))
        }
    }
}

private extension UIFont {
    func withSerifDesign() -> UIFont {
        guard let descriptor = fontDescriptor.withDesign(.serif) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}
