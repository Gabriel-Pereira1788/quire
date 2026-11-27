// The strip above the keyboard: Markdown shortcuts on the left, the assistant on the right.

import QuireEditor
import UIKit

final class FormattingBar: UIInputView {
    var onFormat: (MarkdownFormat) -> Void = { _ in }
    var onAssistant: () -> Void = {}
    var onDismissKeyboard: () -> Void = {}

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 0, height: 46), inputViewStyle: .keyboard)
        allowsSelfSizing = true
        backgroundColor = Theme.Color.surface
        let shortcuts = [
            symbolButton("number", label: "Título", id: "heading", format: .heading),
            textButton("B", label: "Negrito", id: "bold", format: .bold, font: .systemFont(ofSize: 17, weight: .bold)),
            textButton("I", label: "Itálico", id: "italic", format: .italic,
                       font: .italicSystemFont(ofSize: 18)),
            symbolButton("list.bullet", label: "Lista", id: "list", format: .list),
            symbolButton("link", label: "Link", id: "link", format: .link)
        ]
        let trailing: [UIView] = [UIView(), assistantPill(), dismissButton()]
        let row = UIStackView(axis: .horizontal, spacing: 0, views: shortcuts + trailing)
        row.alignment = .center
        addSubviews(row)
        row.pinEdges(to: self, insets: UIEdgeInsets(top: 1, left: 4, bottom: 1, right: 4))
        let hairline = UIView()
        hairline.backgroundColor = Theme.Color.hairline
        addSubviews(hairline)
        NSLayoutConstraint.activate([
            hairline.topAnchor.constraint(equalTo: topAnchor),
            hairline.leadingAnchor.constraint(equalTo: leadingAnchor),
            hairline.trailingAnchor.constraint(equalTo: trailingAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 1)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: 46) }

    private func symbolButton(_ symbol: String, label: String, id: String, format: MarkdownFormat) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: symbol)
        return button(configuration, label: label, id: id) { [weak self] in self?.onFormat(format) }
    }

    private func textButton(_ title: String, label: String, id: String, format: MarkdownFormat,
                            font: UIFont) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: font]))
        return button(configuration, label: label, id: id) { [weak self] in self?.onFormat(format) }
    }

    private func button(_ configuration: UIButton.Configuration, label: String, id: String,
                        action: @escaping () -> Void) -> UIButton {
        var configuration = configuration
        configuration.baseForegroundColor = Theme.Color.ink
        let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
        button.accessibilityLabel = label
        button.accessibilityIdentifier = "format.\(id)"
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return button
    }

    private func assistantPill() -> UIButton {
        var configuration = UIButton.Configuration.filled()
        configuration.image = UIImage(systemName: "text.bubble")
        configuration.imagePadding = 6
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = Theme.Color.card
        configuration.baseForegroundColor = Theme.Color.pencil
        configuration.attributedTitle = AttributedString("Assistente",
                                                         attributes: AttributeContainer([.font: Theme.Font.bodyStrong]))
        let pill = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
            self?.onAssistant()
        })
        pill.accessibilityIdentifier = "format.assistant"
        return pill
    }

    private func dismissButton() -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: "keyboard.chevron.compact.down")
        return button(configuration, label: "Ocultar teclado", id: "dismiss") { [weak self] in
            self?.onDismissKeyboard()
        }
    }
}
