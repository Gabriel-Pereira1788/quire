// Thin bar under the text: save state on the left, word count on the right.

import QuireDomain
import UIKit

final class EditorStatusBar: UIView {
    private let stateLabel = UILabel()
    private let countLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.Color.canvas
        [stateLabel, countLabel].forEach {
            $0.font = Theme.Font.caption
            $0.textColor = Theme.Color.textTertiary
        }
        stateLabel.accessibilityIdentifier = "editor.saveState"
        let stack = UIStackView(axis: .horizontal, spacing: 8, views: [stateLabel, UIView(), countLabel])
        addSubviews(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: readableContentGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: readableContentGuide.trailingAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(saveState: SaveState, words: Int) {
        countLabel.text = "\(words) words"
        switch saveState {
        case .saved: stateLabel.text = "Saved"
        case .saving: stateLabel.text = "Saving…"
        case .failed: stateLabel.text = "Couldn’t save"
        }
        stateLabel.textColor = saveState == .saving ? Theme.Color.textTertiary : Theme.Color.textSecondary
    }
}
