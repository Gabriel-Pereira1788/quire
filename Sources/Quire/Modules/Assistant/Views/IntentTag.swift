import QuireDesignTokens
import QuireDomain
import SwiftUI

struct IntentTag: View {
    let kind: IntentKind
    var body: some View {
        let (fg, border): (Color, Color) = {
            switch kind {
            case .improves, .reorders: return (Q.Color.accentText, Q.Color.accent.opacity(0.35))
            case .newIdea: return (Q.Color.notice, Q.Color.noticeBorder)
            case .question: return (Q.Color.textSecondary, Q.Color.borderStrong)
            }
        }()
        Text(kind.title)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, Q.Space.s)
            .padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: Q.Radius.sm).strokeBorder(border))
    }
}
