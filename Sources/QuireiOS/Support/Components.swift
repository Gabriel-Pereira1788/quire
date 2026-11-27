// Reusable pieces: buttons and the empty state shown by the library, editor and assistant.

import UIKit

@MainActor
enum Components {
    enum ButtonKind { case primary, secondary, plain }

    static func button(_ title: String, kind: ButtonKind = .secondary, action: @escaping () -> Void) -> UIButton {
        var configuration: UIButton.Configuration
        switch kind {
        case .primary:
            configuration = .filled()
            configuration.baseBackgroundColor = Theme.Color.accent
            configuration.baseForegroundColor = Theme.Color.onAccent
        case .secondary:
            configuration = .tinted()
            configuration.baseBackgroundColor = Theme.Color.raised
            configuration.baseForegroundColor = Theme.Color.textPrimary
        case .plain:
            configuration = .plain()
            configuration.baseForegroundColor = Theme.Color.accentText
        }
        configuration.title = title
        configuration.cornerStyle = .medium
        return UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
    }
}

final class EmptyStateView: UIView {
    init(title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        super.init(frame: .zero)
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = Theme.Font.title
        titleLabel.textColor = Theme.Color.textPrimary
        titleLabel.textAlignment = .center
        let messageLabel = UILabel()
        messageLabel.text = message
        messageLabel.font = Theme.Font.body
        messageLabel.textColor = Theme.Color.textSecondary
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        let stack = UIStackView(axis: .vertical, spacing: 8, views: [titleLabel, messageLabel])
        stack.alignment = .center
        if let actionTitle, let action {
            stack.addArrangedSubview(Components.button(actionTitle, kind: .primary, action: action))
            stack.setCustomSpacing(16, after: messageLabel)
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
