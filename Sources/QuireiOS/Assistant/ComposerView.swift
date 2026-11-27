// The message box: optional quoted passage, a growing text view and a send button.

import UIKit

final class ComposerView: UIView, UITextViewDelegate {
    var onSend: () -> Void = {}
    var onTextChange: (String) -> Void = { _ in }
    var onRemoveQuote: () -> Void = {}
    var onBeginEditing: () -> Void = {}

    private let textView = UITextView()
    private let placeholder = UILabel()
    private let quoteLabel = UILabel()
    private lazy var quoteRow = makeQuoteRow()
    private lazy var sendButton = makeSendButton()
    private let maxHeight: CGFloat = 120

    var text: String {
        get { textView.text }
        set {
            textView.text = newValue
            placeholder.isHidden = !newValue.isEmpty
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.Color.menu
        textView.delegate = self
        textView.font = Theme.Font.body
        textView.textColor = Theme.Color.textPrimary
        textView.backgroundColor = Theme.Color.field
        textView.layer.cornerRadius = 18
        textView.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        textView.isScrollEnabled = false
        textView.accessibilityLabel = "Ask about this document"
        textView.accessibilityIdentifier = "assistant.composer"
        placeholder.text = "Ask about this document"
        placeholder.font = Theme.Font.body
        placeholder.textColor = Theme.Color.textTertiary
        placeholder.isUserInteractionEnabled = false
        textView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        sendButton.setContentHuggingPriority(.required, for: .horizontal)
        let inputRow = UIStackView(axis: .horizontal, spacing: 8, views: [textView, sendButton])
        inputRow.alignment = .bottom
        let stack = UIStackView(axis: .vertical, spacing: 8, views: [quoteRow, inputRow])
        addSubviews(stack)
        textView.addSubviews(placeholder)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12))
        NSLayoutConstraint.activate([
            placeholder.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: 15),
            placeholder.topAnchor.constraint(equalTo: textView.topAnchor, constant: 10),
            textView.heightAnchor.constraint(lessThanOrEqualToConstant: maxHeight)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(quote: String?, canSend: Bool) {
        quoteRow.isHidden = quote == nil
        quoteLabel.text = quote.map { "“\($0)”" }
        sendButton.isEnabled = canSend && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func textViewDidBeginEditing(_ textView: UITextView) {
        onBeginEditing()
    }

    func textViewDidChange(_ textView: UITextView) {
        placeholder.isHidden = !textView.text.isEmpty
        textView.isScrollEnabled = textView.sizeThatFits(CGSize(width: textView.bounds.width,
                                                               height: .greatestFiniteMagnitude)).height > maxHeight
        onTextChange(textView.text)
    }

    private func makeQuoteRow() -> UIView {
        quoteLabel.font = Theme.Font.serif
        quoteLabel.textColor = Theme.Color.textSecondary
        quoteLabel.numberOfLines = 2
        let removeAction = UIAction(image: UIImage(systemName: "xmark.circle.fill")) { [weak self] _ in
            self?.onRemoveQuote()
        }
        let remove = UIButton(type: .system, primaryAction: removeAction)
        remove.tintColor = Theme.Color.textTertiary
        remove.accessibilityLabel = "Remove quoted passage"
        let row = UIStackView(axis: .horizontal, spacing: 8, views: [quoteLabel, remove])
        row.alignment = .center
        row.isHidden = true
        return row
    }

    private func makeSendButton() -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: "arrow.up.circle.fill")
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 32)
        configuration.baseForegroundColor = Theme.Color.accent
        let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in self?.onSend() })
        button.accessibilityLabel = "Send"
        button.accessibilityIdentifier = "assistant.send"
        return button
    }
}
