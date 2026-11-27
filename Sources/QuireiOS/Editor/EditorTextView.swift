// The writing surface: a UITextView set up for Markdown, with undoable programmatic replacement.

import QuireEditor
import UIKit

final class EditorTextView: UITextView {
    init() {
        super.init(frame: .zero, textContainer: nil)
        backgroundColor = .clear
        tintColor = Theme.Color.accent
        textContainer.lineFragmentPadding = 0
        textContainerInset = UIEdgeInsets(top: 24, left: 20, bottom: 24, right: 8)
        keyboardDismissMode = .interactive
        alwaysBounceVertical = true
        typingAttributes = MarkdownStyler.baseAttributes
        accessibilityLabel = "Document text"
        accessibilityIdentifier = "editor.text"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func style() {
        guard markedTextRange == nil else { return }
        MarkdownStyler.style(textStorage)
        typingAttributes = MarkdownStyler.baseAttributes
    }

    func apply(_ edit: TextEdit) {
        guard replace(range: edit.range, with: edit.replacement) else { return }
        selectedRange = edit.selection
    }

    func replace(range: NSRange, with text: String) -> Bool {
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length),
              let textRange = textRange(from: start, to: end) else { return false }
        replace(textRange, withText: text)
        selectedRange = NSRange(location: range.location, length: (text as NSString).length)
        return true
    }
}
