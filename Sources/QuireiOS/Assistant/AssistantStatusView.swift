// One line above the composer: "Pensando…" with pulsing dots, or an error that says nothing was changed.

import UIKit

final class AssistantStatusView: UIView {
    var onDismiss: () -> Void = {}

    private let label = UILabel()
    private let dots = UIStackView(axis: .horizontal, spacing: 4)
    private lazy var dismissButton = Components.button("Dispensar", kind: .quiet, height: 32) { [weak self] in
        self?.onDismiss()
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = Theme.Font.voice
        label.numberOfLines = 0
        for alpha in [1, 0.55, 0.25] as [CGFloat] {
            let dot = UIView()
            dot.backgroundColor = Theme.Color.pencil.withAlphaComponent(alpha)
            dot.layer.cornerRadius = 3
            dot.widthAnchor.constraint(equalToConstant: 6).isActive = true
            dot.heightAnchor.constraint(equalToConstant: 6).isActive = true
            dots.addArrangedSubview(dot)
        }
        let stack = UIStackView(axis: .horizontal, spacing: 10, views: [dots, label, dismissButton])
        stack.alignment = .center
        addSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 8))
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(isWorking: Bool, error: String?) {
        isHidden = !isWorking && error == nil
        dots.isHidden = !isWorking
        dismissButton.isHidden = isWorking
        label.text = isWorking ? "Pensando · lendo o documento" : error
        label.textColor = isWorking ? Theme.Color.pencil : Theme.Color.error
    }
}
