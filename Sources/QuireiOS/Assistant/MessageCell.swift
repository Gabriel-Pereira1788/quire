// One chat message. The author's words sit in a soft bubble; the assistant writes straight on the
// panel, in pencil, with its intent chip first and any proposal as a card.

import QuireDomain
import UIKit

final class MessageCell: UITableViewCell {
    static let identifier = "MessageCell"

    private let bubble = UIView()
    private let quoteLabel = UILabel()
    private let bodyLabel = UILabel()
    private let sampleLabel = UILabel()
    private let proposalCard = ProposalCardView()
    private var chipRow: UIView?
    private var insetConstraints: [NSLayoutConstraint] = []
    private let column = UIStackView(axis: .vertical, spacing: 8)
    private var assistantLeading: NSLayoutConstraint?
    private var userLeading: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        bubble.layer.cornerRadius = 16
        quoteLabel.font = Theme.Font.serifProposal
        quoteLabel.numberOfLines = 3
        bodyLabel.numberOfLines = 0
        sampleLabel.font = Theme.Font.caption
        sampleLabel.textColor = Theme.Color.ink2
        sampleLabel.text = "Resposta de exemplo — modo demonstração"
        column.alignment = .fill
        [quoteLabel, bodyLabel, proposalCard, sampleLabel].forEach(column.addArrangedSubview)
        bubble.addSubviews(column)
        insetConstraints = [
            column.topAnchor.constraint(equalTo: bubble.topAnchor),
            column.leadingAnchor.constraint(equalTo: bubble.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: bubble.trailingAnchor),
            column.bottomAnchor.constraint(equalTo: bubble.bottomAnchor)
        ]
        NSLayoutConstraint.activate(insetConstraints)
        contentView.addSubviews(bubble)
        assistantLeading = bubble.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16)
        userLeading = bubble.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 48)
        NSLayoutConstraint.activate([
            bubble.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            bubble.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 9),
            bubble.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -9)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func configure(_ message: ChatMessage, onReview: @escaping (Proposal) -> Void) {
        let isUser = message.role == .user
        let inset: CGFloat = isUser ? 14 : 0
        bubble.backgroundColor = isUser ? Theme.Color.userBubble : .clear
        insetConstraints[0].constant = isUser ? 10 : 0
        insetConstraints[1].constant = inset
        insetConstraints[2].constant = -inset
        insetConstraints[3].constant = isUser ? -10 : 0
        assistantLeading?.isActive = !isUser
        userLeading?.isActive = isUser
        replaceChip(message.proposal.map { IntentChipView(kind: $0.intent) })
        quoteLabel.text = message.quote.map { "“\($0)”" }
        quoteLabel.textColor = isUser ? Theme.Color.ink : Theme.Color.ink2
        quoteLabel.isHidden = message.quote == nil
        bodyLabel.font = Theme.Font.voice
        bodyLabel.textColor = isUser ? Theme.Color.ink : Theme.Color.pencil
        bodyLabel.attributedText = Self.markdown(message.text, color: bodyLabel.textColor)
        bodyLabel.isHidden = message.proposal != nil
        proposalCard.isHidden = message.proposal == nil
        sampleLabel.isHidden = !(message.isDemo && message.proposal == nil && !isUser)
        if let proposal = message.proposal { proposalCard.configure(proposal) { onReview(proposal) } }
    }

    private func replaceChip(_ newChip: IntentChipView?) {
        if let chipRow {
            column.removeArrangedSubview(chipRow)
            chipRow.removeFromSuperview()
        }
        chipRow = nil
        guard let newChip else { return }
        let row = UIStackView(axis: .horizontal, spacing: 0, views: [newChip, UIView()])
        column.insertArrangedSubview(row, at: 0)
        chipRow = row
    }

    private static func markdown(_ text: String, color: UIColor?) -> NSAttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let parsed = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        let result = NSMutableAttributedString(parsed)
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = 1.2
        result.addAttributes([.foregroundColor: color ?? Theme.Color.ink, .font: Theme.Font.voice,
                              .paragraphStyle: style], range: NSRange(location: 0, length: result.length))
        return result
    }
}
