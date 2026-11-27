// One chat message: optional quoted passage, Markdown text and, for suggestions, a proposal card.

import QuireDomain
import UIKit

final class MessageCell: UITableViewCell {
    static let identifier = "MessageCell"

    private let bubble = UIView()
    private let quoteLabel = UILabel()
    private let bodyLabel = UILabel()
    private let proposalCard = ProposalCardView()
    private var leading: NSLayoutConstraint?
    private var trailing: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        bubble.layer.cornerRadius = 16
        quoteLabel.font = Theme.Font.serif
        quoteLabel.textColor = Theme.Color.textSecondary
        quoteLabel.numberOfLines = 3
        bodyLabel.font = Theme.Font.body
        bodyLabel.numberOfLines = 0
        let stack = UIStackView(axis: .vertical, spacing: 8, views: [quoteLabel, bodyLabel, proposalCard])
        bubble.addSubviews(stack)
        stack.pinEdges(to: bubble, insets: UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14))
        contentView.addSubviews(bubble)
        leading = bubble.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor)
        trailing = bubble.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        NSLayoutConstraint.activate([
            bubble.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            bubble.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            bubble.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: 0.9)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func configure(_ message: ChatMessage,
                   onReview: @escaping (Proposal) -> Void,
                   onCopy: @escaping (Proposal) -> Void) {
        let isUser = message.role == .user
        bubble.backgroundColor = isUser ? Theme.Color.raised : .clear
        leading?.isActive = !isUser
        trailing?.isActive = isUser
        quoteLabel.text = message.quote.map { "“\($0)”" }
        quoteLabel.isHidden = message.quote == nil
        bodyLabel.attributedText = Self.markdown(message.text, color: Theme.Color.textPrimary)
        proposalCard.isHidden = message.proposal == nil
        if let proposal = message.proposal {
            proposalCard.configure(proposal, onReview: { onReview(proposal) }, onCopy: { onCopy(proposal) })
        }
    }

    private static func markdown(_ text: String, color: UIColor) -> NSAttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let parsed = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        let result = NSMutableAttributedString(parsed)
        let full = NSRange(location: 0, length: result.length)
        result.addAttributes([.foregroundColor: color, .font: Theme.Font.body], range: full)
        return result
    }
}
