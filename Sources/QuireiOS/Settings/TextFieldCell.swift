// A settings row with a caption and a single-line text field.

import UIKit

final class TextFieldCell: UITableViewCell {
    let textField = UITextField()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Theme.Color.raised
        selectionStyle = .none
        textField.font = Theme.Font.body
        textField.textColor = Theme.Color.textPrimary
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.clearButtonMode = .whileEditing
        contentView.addSubviews(textField)
        NSLayoutConstraint.activate([
            textField.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            textField.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            textField.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            textField.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func configure(placeholder: String, text: String, isSecure: Bool) {
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder, attributes: [.foregroundColor: Theme.Color.textTertiary])
        textField.text = text
        textField.isSecureTextEntry = isSecure
    }
}
