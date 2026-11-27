import AppKit

/// Bridge from SwiftUI to the live NSTextView: lets the app apply
/// approved changes through the text system so they are undoable with ⌘Z.
@MainActor
final class EditorViewModel: ObservableObject {
    weak var textView: QuireTextView?

    var currentText: String { textView?.string ?? "" }

    /// Replaces `original` (expected at `range`) with `replacement` as one undoable step.
    /// If the user has edited since the proposal was made, falls back to locating `original`.
    @discardableResult
    func replace(original: String, at range: NSRange, with replacement: String, actionName: String) -> Bool {
        guard let tv = textView else { return false }
        let ns = tv.string as NSString
        var target = range
        let fits = NSMaxRange(range) <= ns.length && ns.substring(with: range) == original
        if !fits {
            let found = ns.range(of: original)
            guard found.location != NSNotFound else { return false }
            target = found
        }
        guard tv.shouldChangeText(in: target, replacementString: replacement) else { return false }
        tv.textStorage?.replaceCharacters(in: target, with: replacement)
        tv.didChangeText()
        tv.undoManager?.setActionName(actionName)
        tv.setSelectedRange(NSRange(location: target.location, length: (replacement as NSString).length))
        tv.scrollRangeToVisible(tv.selectedRange())
        tv.window?.makeFirstResponder(tv)
        return true
    }

    func focus() { textView?.window?.makeFirstResponder(textView) }
}
