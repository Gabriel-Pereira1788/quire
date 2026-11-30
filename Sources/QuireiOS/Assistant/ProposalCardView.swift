// A proposal in the conversation: the suggested text in pencil, and Revisar while it is still pending.

import QuireDomain
import QuireReview
import UIKit

final class ProposalCardView: UIView {
    private let textLabel = UILabel()
    private let footerLabel = UILabel()
    private lazy var reviewButton: UIButton = {
        let button = Components.button("Revisar", kind: .primary, height: 36) { [weak self] in self?.onReview() }
        button.accessibilityIdentifier = "assistant.review"
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }()
    private var onReview: () -> Void = {}

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.Color.card
        layer.cornerRadius = 12
        layer.borderWidth = 1
        layer.borderColor = Theme.Color.hairline.cgColor
        textLabel.font = Theme.Font.serifProposal
        textLabel.textColor = Theme.Color.pencil
        textLabel.numberOfLines = 0
        footerLabel.font = Theme.Font.caption
        footerLabel.textColor = Theme.Color.ink2
        footerLabel.numberOfLines = 0
        let footer = UIStackView(axis: .horizontal, spacing: 8, views: [footerLabel, reviewButton])
        footer.alignment = .center
        let stack = UIStackView(axis: .vertical, spacing: 10, views: [textLabel, footer])
        addSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    private static func codeDiff(_ proposal: Proposal) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let font = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        for line in LineDiff.visible(LineDiff.diff(proposal.original, proposal.revised)) {
            let mark = line.op == .inserted ? "+ " : (line.op == .removed ? "− " : "  ")
            let (color, fill) = Self.diffColors(line.op)
            out.append(NSAttributedString(string: mark + line.text + "\n", attributes: [
                .font: font, .foregroundColor: color, .backgroundColor: fill]))
        }
        return out
    }

    private static func diffColors(_ op: WordDiff.Op) -> (UIColor, UIColor) {
        switch op {
        case .inserted: return (Theme.Color.inserted, Theme.Color.insertedFill)
        case .removed: return (Theme.Color.removed, Theme.Color.removedFill)
        case .same: return (Theme.Color.ink2, .clear)
        }
    }

    func configure(_ proposal: Proposal, onReview: @escaping () -> Void) {
        self.onReview = onReview
        if proposal.isEdit {
            textLabel.attributedText = Self.codeDiff(proposal)
        } else {
            textLabel.attributedText = nil
            textLabel.text = proposal.revised
        }
        reviewButton.isHidden = proposal.status != .pending
        switch proposal.status {
        case .pending:
            let swaps = DiffRenderer.changeCount(original: proposal.original, revised: proposal.revised)
            footerLabel.text = "Proposta · \(swaps) \(swaps == 1 ? "troca" : "trocas") · nada aplicado ainda"
            footerLabel.textColor = Theme.Color.ink2
        case .applied:
            footerLabel.text = "Proposta aplicada"
            footerLabel.textColor = Theme.Color.accent
        case .discarded:
            footerLabel.text = "Proposta descartada"
            footerLabel.textColor = Theme.Color.ink2
        }
    }
}
