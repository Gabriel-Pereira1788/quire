// The message box: optional quoted passage, a growing field, and a button that turns into Stop.

import UIKit

final class ComposerView: UIView, UITextViewDelegate {
    enum State { case idle(canSend: Bool), working }

    var onSend: () -> Void = {}
    var onStop: () -> Void = {}
    var onTextChange: (String) -> Void = { _ in }
    var onRemoveQuote: () -> Void = {}
    var onBeginEditing: () -> Void = {}

    private let textView = UITextView()
    private let placeholder = UILabel()
    private let quoteLabel = UILabel()
    private lazy var quoteRow = makeQuoteRow()
    private lazy var actionButton = makeActionButton()
    private var state = State.idle(canSend: false)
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
        backgroundColor = Theme.Color.surface
        textView.delegate = self
        textView.font = Theme.Font.body
        textView.textColor = Theme.Color.ink
        textView.backgroundColor = Theme.Color.card
        textView.layer.cornerRadius = 22
        textView.layer.borderWidth = 1
        textView.layer.borderColor = Theme.Color.fieldBorder.cgColor
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        textView.isScrollEnabled = false
        textView.accessibilityLabel = "Mensagem para o assistente"
        textView.accessibilityIdentifier = "assistant.composer"
        placeholder.text = "Pergunte sobre o documento"
        placeholder.font = Theme.Font.body
        placeholder.textColor = Theme.Color.ink2
        placeholder.isUserInteractionEnabled = false
        textView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        actionButton.setContentHuggingPriority(.required, for: .horizontal)
        let inputRow = UIStackView(axis: .horizontal, spacing: 8, views: [textView, actionButton])
        inputRow.alignment = .bottom
        let stack = UIStackView(axis: .vertical, spacing: 8, views: [quoteRow, inputRow])
        addSubviews(stack)
        textView.addSubviews(placeholder)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16))
        NSLayoutConstraint.activate([
            placeholder.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: 17),
            placeholder.topAnchor.constraint(equalTo: textView.topAnchor, constant: 12),
            textView.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            textView.heightAnchor.constraint(lessThanOrEqualToConstant: maxHeight)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(quote: String?, working: Bool) {
        quoteRow.isHidden = quote == nil
        quoteLabel.text = quote.map { "“\($0)”" }
        let canSend = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        apply(working ? .working : .idle(canSend: canSend))
    }

    func textViewDidBeginEditing(_ textView: UITextView) {
        onBeginEditing()
    }

    func textViewDidChange(_ textView: UITextView) {
        placeholder.isHidden = !textView.text.isEmpty
        let fitting = CGSize(width: textView.bounds.width, height: .greatestFiniteMagnitude)
        let height = textView.sizeThatFits(fitting).height
        textView.isScrollEnabled = height > maxHeight
        onTextChange(textView.text)
    }

    private func apply(_ newState: State) {
        state = newState
        var configuration = actionButton.configuration ?? .filled()
        switch newState {
        case .working:
            configuration.baseBackgroundColor = Theme.Color.ink
            configuration.image = UIImage(systemName: "stop.fill")
            actionButton.accessibilityLabel = "Parar resposta"
            actionButton.isEnabled = true
        case .idle(let canSend):
            configuration.baseBackgroundColor = Theme.Color.accent
            configuration.image = UIImage(systemName: "arrow.up")
            actionButton.accessibilityLabel = "Enviar"
            actionButton.isEnabled = canSend
        }
        actionButton.configuration = configuration
    }

    private func makeQuoteRow() -> UIView {
        quoteLabel.font = Theme.Font.serifProposal
        quoteLabel.textColor = Theme.Color.ink2
        quoteLabel.numberOfLines = 2
        let removeAction = UIAction(image: UIImage(systemName: "xmark.circle.fill")) { [weak self] _ in
            self?.onRemoveQuote()
        }
        let remove = UIButton(type: .system, primaryAction: removeAction)
        remove.tintColor = Theme.Color.ink2
        remove.accessibilityLabel = "Remover trecho citado"
        let row = UIStackView(axis: .horizontal, spacing: 8, views: [quoteLabel, remove])
        row.alignment = .center
        row.isHidden = true
        return row
    }

    private func makeActionButton() -> UIButton {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .capsule
        configuration.baseForegroundColor = Theme.Color.onAccent
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
            guard let self else { return }
            if case .working = state { onStop() } else { onSend() }
        })
        button.accessibilityIdentifier = "assistant.send"
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return button
    }
}
