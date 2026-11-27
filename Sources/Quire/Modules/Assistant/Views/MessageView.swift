import SwiftUI
import AppKit
import QuireAssistant
import QuireDesignTokens
import QuireDomain

// MARK: - Messages

struct MessageView: View {
    @EnvironmentObject private var model: AppCoordinator
    let message: ChatMessage

    var body: some View {
        if message.role == .user {
            VStack(alignment: .trailing, spacing: Q.Space.s) {
                if let quote = message.quote {
                    Text("“\(quote)”")
                        .font(Q.Font.proseQuote)
                        .foregroundStyle(Q.Color.textSecondary)
                        .lineLimit(4)
                        .padding(.leading, Q.Space.m + 2)
                        .overlay(alignment: .leading) { Rectangle().fill(Q.Color.accent.opacity(0.4)).frame(width: 2) }
                }
                Text(message.text)
                    .font(Q.Font.body)
                    .foregroundStyle(Q.Color.textPrimary)
                    .padding(.horizontal, Q.Space.l)
                    .padding(.vertical, Q.Space.m)
                    .background(Q.Color.hover, in: RoundedRectangle(cornerRadius: Q.Radius.xl))
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, 40)
        } else {
            VStack(alignment: .leading, spacing: Q.Space.m + 2) {
                Text(Self.markdown(message.text))
                    .font(Q.Font.body)
                    .lineSpacing(3)
                    .foregroundStyle(Q.Color.textProse)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if let proposal = message.proposal { ProposalCard(proposal: proposal) }
                if message.isDemo && message.proposal == nil {
                    Text("Resposta de exemplo — modo demonstração")
                        .font(.system(size: 10.5)).foregroundStyle(Q.Color.textTertiary)
                }
            }
        }
    }

    static func markdown(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}
