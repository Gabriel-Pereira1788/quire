// One message. The author's words sit in a soft bubble; the assistant writes straight on the panel,
// in pencil, with its intent label first and any proposal as a card.

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct MessageView: View {
    let message: ChatMessage

    var body: some View {
        if message.role == .user { author } else { assistant }
    }

    private var author: some View {
        VStack(alignment: .trailing, spacing: Q.Space.s) {
            if let quote = message.quote {
                Text("“\(quote)”")
                    .font(.system(size: 14, design: .serif).italic())
                    .foregroundStyle(Q.Color.textSecondary)
                    .lineLimit(4)
            }
            Text(message.text)
                .font(Q.Font.body)
                .foregroundStyle(Q.Color.textPrimary)
                .padding(.horizontal, Q.Space.l)
                .padding(.vertical, Q.Space.m)
                .background(Q.Color.userBubble, in: UnevenRoundedRectangle(
                    topLeadingRadius: 12, bottomLeadingRadius: 12, bottomTrailingRadius: 4, topTrailingRadius: 12))
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.leading, 40)
    }

    private var assistant: some View {
        VStack(alignment: .leading, spacing: Q.Space.m) {
            if let proposal = message.proposal {
                IntentTag(kind: proposal.intent)
                ProposalCard(proposal: proposal)
            } else {
                Text(Self.markdown(message.text))
                    .font(Q.Font.body)
                    .lineSpacing(3)
                    .foregroundStyle(Q.Color.pencil)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if message.isDemo {
                    Text("Resposta de exemplo — modo demonstração")
                        .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                }
            }
        }
    }

    static func markdown(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}
