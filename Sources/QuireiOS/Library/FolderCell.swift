// One folder row: a disclosure chevron and a folder glyph, like an IDE's file navigator.
// Tapping toggles expand/collapse in place — folders never push a new screen.

import QuireDomain
import UIKit

final class FolderCell: UITableViewCell {
    private let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
    private let icon = UIImageView(image: UIImage(systemName: "folder.fill"))
    private let label = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        chevron.tintColor = Theme.Color.ink2
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        icon.tintColor = Theme.Color.accent
        icon.setContentHuggingPriority(.required, for: .horizontal)
        label.font = Theme.Font.bodyStrong
        label.textColor = Theme.Color.ink
        let stack = UIStackView(axis: .horizontal, spacing: 8, views: [chevron, icon, label])
        stack.alignment = .center
        contentView.addSubviews(stack)
        stack.pinEdges(to: contentView, insets: UIEdgeInsets(top: 10, left: 20, bottom: 10, right: 20))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func configure(_ folder: Folder, isExpanded: Bool) {
        label.text = folder.name
        label.accessibilityIdentifier = folder.name
        chevron.transform = isExpanded ? CGAffineTransform(rotationAngle: .pi / 2) : .identity
        accessibilityLabel = folder.name
        accessibilityIdentifier = "library.folder.\(folder.id.uuidString)"
    }
}
