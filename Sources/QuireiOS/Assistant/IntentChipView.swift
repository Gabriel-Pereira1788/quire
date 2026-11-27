// The small outlined label that always comes before what the assistant says, so its intent is never hidden.

import QuireDomain
import UIKit

final class IntentChipView: UIView {
    init(kind: IntentKind) {
        super.init(frame: .zero)
        let isNewIdea = kind == .newIdea
        let tint = isNewIdea ? Theme.Color.newIdea : Theme.Color.pencil
        backgroundColor = isNewIdea ? Theme.Color.newIdeaFill : .clear
        layer.cornerRadius = 12
        layer.borderWidth = 1
        layer.borderColor = (isNewIdea ? Theme.Color.noticeBorder : Theme.Color.fieldBorder).cgColor
        let icon = UIImageView(image: UIImage(systemName: Self.symbol(for: kind)))
        icon.tintColor = tint
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        let label = UILabel()
        label.text = kind.title
        label.font = Theme.Font.label
        label.textColor = tint
        let stack = UIStackView(axis: .horizontal, spacing: 6, views: [icon, label])
        stack.alignment = .center
        addSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9))
        isAccessibilityElement = true
        accessibilityLabel = kind.title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    private static func symbol(for kind: IntentKind) -> String {
        switch kind {
        case .improves: return "pencil"
        case .reorders: return "arrow.up.and.down"
        case .question: return "questionmark.circle"
        case .newIdea: return "plus.circle"
        }
    }
}
