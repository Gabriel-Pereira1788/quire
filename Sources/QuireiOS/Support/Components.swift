// Reusable pieces: buttons in three weights, the intent chip and the empty state.

import UIKit

@MainActor
enum Components {
    enum ButtonKind { case primary, secondary, quiet }

    static func button(_ title: String, kind: ButtonKind = .secondary, height: CGFloat = 44,
                       action: @escaping () -> Void) -> UIButton {
        var configuration = UIButton.Configuration.filled()
        var background = configuration.background
        background.cornerRadius = 13
        switch kind {
        case .primary:
            background.backgroundColor = Theme.Color.accent
            configuration.baseForegroundColor = Theme.Color.onAccent
        case .secondary:
            background.backgroundColor = Theme.Color.card
            background.strokeColor = Theme.Color.fieldBorder
            background.strokeWidth = 1
            configuration.baseForegroundColor = Theme.Color.ink
        case .quiet:
            background.backgroundColor = .clear
            configuration.baseForegroundColor = Theme.Color.ink2
        }
        configuration.background = background
        configuration.attributedTitle = AttributedString(title, attributes: AttributeContainer([
            .font: kind == .primary ? Theme.Font.button : Theme.Font.bodyStrong
        ]))
        let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: height).isActive = true
        return button
    }
}

final class EmptyStateView: UIView {
    init(title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        super.init(frame: .zero)
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = Theme.Font.title
        titleLabel.textColor = Theme.Color.ink
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        let messageLabel = UILabel()
        messageLabel.text = message
        messageLabel.font = Theme.Font.body
        messageLabel.textColor = Theme.Color.ink2
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        let stack = UIStackView(axis: .vertical, spacing: 8, views: [titleLabel, messageLabel])
        stack.alignment = .center
        if let actionTitle, let action {
            let button = Components.button(actionTitle, kind: .primary, action: action)
            button.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24)
            stack.addArrangedSubview(button)
            stack.setCustomSpacing(20, after: messageLabel)
        }
        addSubviews(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor, constant: -16)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }
}
