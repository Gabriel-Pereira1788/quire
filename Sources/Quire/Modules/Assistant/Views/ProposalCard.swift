import SwiftUI
import AppKit
import QuireAssistant
import QuireDesignTokens
import QuireDomain

struct ProposalCard: View {
    @EnvironmentObject private var model: AppCoordinator
    let proposal: Proposal

    var body: some View {
        VStack(alignment: .leading, spacing: Q.Space.m) {
            HStack(spacing: Q.Space.s) {
                IntentTag(kind: proposal.intent)
                Text(proposal.isDemo ? "demo · local cleanup" : "no new claims")
                    .font(.system(size: 10.5)).foregroundStyle(Q.Color.textTertiary)
                Spacer()
                statusBadge
            }
            Text(proposal.revised)
                .font(Q.Font.proseSmall)
                .lineSpacing(3)
                .foregroundStyle(Q.Color.textProse)
                .lineLimit(6)
                .textSelection(.enabled)
            if proposal.status == .pending {
                HStack(spacing: Q.Space.s) {
                    Button("Review change") { model.review(proposal) }
                        .buttonStyle(QButtonStyle(kind: .primary, small: true))
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(proposal.revised, forType: .string)
                    }
                    .buttonStyle(QButtonStyle(kind: .secondary, small: true))
                }
            }
        }
        .padding(.horizontal, Q.Space.l)
        .padding(.vertical, Q.Space.m + 2)
        .background(Q.Color.menu.opacity(0.6), in: RoundedRectangle(cornerRadius: Q.Radius.lg))
        .overlay(RoundedRectangle(cornerRadius: Q.Radius.lg).strokeBorder(Q.Color.borderStrong.opacity(0.8)))
    }

    @ViewBuilder private var statusBadge: some View {
        switch proposal.status {
        case .applied:
            Label("Applied", systemImage: "checkmark")
                .font(.system(size: 10.5))
                .foregroundStyle(Q.Color.accentText)
        case .discarded: Text("Discarded").font(.system(size: 10.5)).foregroundStyle(Q.Color.textTertiary)
        case .pending: EmptyView()
        }
    }
}
