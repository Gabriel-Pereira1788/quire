// A proposal in the conversation: the suggested text in pencil, and Revisar while nothing is decided.

import QuireDesignTokens
import QuireDomain
import QuireReview
import SwiftUI

struct ProposalCard: View {
    @EnvironmentObject private var model: AppCoordinator
    let proposal: Proposal

    var body: some View {
        VStack(alignment: .leading, spacing: Q.Space.m) {
            if proposal.isEdit {
                CodeDiffView(original: proposal.original, revised: proposal.revised)
            } else {
                Text(proposal.revised)
                    .font(.system(size: 15, design: .serif))
                    .lineSpacing(3)
                    .foregroundStyle(Q.Color.pencil)
                    .lineLimit(8)
                    .textSelection(.enabled)
            }
            HStack(spacing: Q.Space.m) {
                Text(footer).font(Q.Font.caption).foregroundStyle(footerColor)
                Spacer(minLength: Q.Space.s)
                if proposal.status == .pending && proposal.isEdit {
                    Button("Descartar") { model.discard(proposal) }
                        .buttonStyle(QButtonStyle(kind: .ghost, small: true))
                    Button("Aceitar") { model.apply(proposal, revised: proposal.revised) }
                        .buttonStyle(QButtonStyle(kind: .primary, small: true))
                } else if proposal.status == .pending {
                    Button("Revisar") { model.review(proposal) }
                        .buttonStyle(QButtonStyle(kind: .primary, small: true))
                }
            }
        }
        .padding(.horizontal, Q.Space.l + 2)
        .padding(.vertical, Q.Space.l)
        .background(Q.Color.card, in: RoundedRectangle(cornerRadius: Q.Radius.xxl))
        .overlay(RoundedRectangle(cornerRadius: Q.Radius.xxl).strokeBorder(Q.Color.border))
    }

    private var footer: String {
        switch proposal.status {
        case .pending:
            if proposal.isEdit { return "Nada escrito ainda" }
            let swaps = WordDiff.changeCount(original: proposal.original, revised: proposal.revised)
            return "Proposta · \(swaps) \(swaps == 1 ? "troca" : "trocas") · nada aplicado ainda"
        case .applied: return "Proposta aplicada"
        case .discarded: return "Proposta descartada"
        }
    }

    private var footerColor: Color { proposal.status == .applied ? Q.Color.accent : Q.Color.textSecondary }
}
