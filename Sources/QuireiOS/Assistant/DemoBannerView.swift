// Honest notice shown while replies come from demo mode instead of a model.

import UIKit

final class DemoBannerView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.Color.noticeFill
        label.font = Theme.Font.note
        label.textColor = Theme.Color.newIdea
        label.numberOfLines = 0
        label.text = "Modo demonstração. A IA não lê seu texto."
        addSubviews(label)
        label.pinEdges(to: self, insets: UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16))
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(isDemo: Bool) {
        isHidden = !isDemo
    }
}
