// Honest notice shown while replies come from demo mode instead of a model.

import UIKit

final class DemoBannerView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.Color.noticeFill
        label.font = Theme.Font.caption
        label.textColor = Theme.Color.notice
        label.numberOfLines = 0
        addSubviews(label)
        label.pinEdges(to: self, insets: UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16))
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(reason: String?) {
        label.text = reason.map { "Sample replies. " + $0.replacingOccurrences(of: " (⌘,)", with: "") }
        isHidden = reason == nil
    }
}
