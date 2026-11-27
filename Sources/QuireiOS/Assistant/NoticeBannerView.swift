// A single-line neutral notice above the conversation.

import UIKit

final class NoticeBannerView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.Color.noticeFill
        label.font = Theme.Font.note
        label.textColor = Theme.Color.newIdea
        label.numberOfLines = 0
        addSubviews(label)
        label.pinEdges(to: self, insets: UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16))
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(_ notice: AssistantNotice?) {
        label.text = notice?.text
        isHidden = notice == nil
    }
}
