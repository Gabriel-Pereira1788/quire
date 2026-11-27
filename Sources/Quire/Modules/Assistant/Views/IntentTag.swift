// The outlined label that always comes before what the assistant says, so its intent is never hidden.

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct IntentTag: View {
    let kind: IntentKind

    private var isNewIdea: Bool { kind == .newIdea }

    var body: some View {
        Label(kind.title, systemImage: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(isNewIdea ? Q.Color.notice : Q.Color.pencil)
            .padding(.horizontal, Q.Space.m)
            .frame(height: 22)
            .background(isNewIdea ? Q.Color.newIdeaFill : .clear, in: Capsule())
            .overlay(Capsule().strokeBorder(isNewIdea ? Q.Color.noticeBorder : Q.Color.borderStrong))
    }

    private var symbol: String {
        switch kind {
        case .improves: return "pencil"
        case .reorders: return "arrow.up.and.down"
        case .question: return "questionmark.circle"
        case .newIdea: return "plus.circle"
        }
    }
}
