// A suggested change inside a conversation: notes, and Review / Copy while it is still pending.

import QuireDomain
import UIKit

final class ProposalCardView: UIView {
    private let notesLabel = UILabel()
    private let statusLabel = UILabel()
    private let buttons = UIStackView(axis: .horizontal, spacing: 8)
    private var onReview: () -> Void = {}
    private var onCopy: () -> Void = {}

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.Color.raised
        layer.cornerRadius = 12
        notesLabel.font = Theme.Font.caption
        notesLabel.textColor = Theme.Color.textSecondary
        notesLabel.numberOfLines = 0
        statusLabel.font = Theme.Font.label
        let review = Components.button("Review change", kind: .primary) { [weak self] in self?.onReview() }
        review.accessibilityIdentifier = "assistant.review"
        buttons.addArrangedSubview(review)
        buttons.addArrangedSubview(Components.button("Copy") { [weak self] in self?.onCopy() })
        let stack = UIStackView(axis: .vertical, spacing: 8, views: [notesLabel, buttons, statusLabel])
        stack.alignment = .leading
        addSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func configure(_ proposal: Proposal, onReview: @escaping () -> Void, onCopy: @escaping () -> Void) {
        self.onReview = onReview
        self.onCopy = onCopy
        notesLabel.text = proposal.intent.title
        buttons.isHidden = proposal.status != .pending
        statusLabel.isHidden = proposal.status == .pending
        switch proposal.status {
        case .applied:
            statusLabel.text = "Applied"
            statusLabel.textColor = Theme.Color.accentText
        case .discarded:
            statusLabel.text = "Discarded"
            statusLabel.textColor = Theme.Color.textTertiary
        case .pending:
            break
        }
    }
}
