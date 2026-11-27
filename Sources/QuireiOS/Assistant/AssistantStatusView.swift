// One-line strip above the composer: progress with Stop, or an error with Dismiss.

import UIKit

final class AssistantStatusView: UIView {
    var onStop: () -> Void = {}
    var onDismiss: () -> Void = {}

    private let label = UILabel()
    private lazy var stopButton = Components.button("Stop", kind: .plain) { [weak self] in self?.onStop() }
    private lazy var dismissButton = Components.button("Dismiss", kind: .plain) { [weak self] in self?.onDismiss() }

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = Theme.Font.caption
        label.numberOfLines = 0
        let stack = UIStackView(axis: .horizontal, spacing: 8, views: [label, stopButton, dismissButton])
        stack.alignment = .center
        addSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: 4, left: 16, bottom: 4, right: 8))
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(isWorking: Bool, error: String?) {
        isHidden = !isWorking && error == nil
        stopButton.isHidden = !isWorking
        dismissButton.isHidden = isWorking
        label.text = isWorking ? "Reading the document…" : error
        label.textColor = isWorking ? Theme.Color.textTertiary : Theme.Color.danger
    }
}
