import SwiftUI
import AppKit
import QuireAssistant
import QuireDesignTokens
import QuireEditor

final class QuireTextView: NSTextView {
    var onAction: ((SelectionAction) -> Void)?

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        guard selectedRange().length > 0 else { return menu }
        var index = 0
        for action in SelectionAction.allCases {
            let item = NSMenuItem(title: action.title, action: #selector(runAction(_:)), keyEquivalent: "")
            item.representedObject = action.rawValue
            item.target = self
            item.image = NSImage(systemSymbolName: action.symbol, accessibilityDescription: nil)
            menu.insertItem(item, at: index); index += 1
        }
        menu.insertItem(.separator(), at: index)
        return menu
    }

    @objc private func runAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let action = SelectionAction(rawValue: raw) else { return }
        onAction?(action)
    }

    /// Keep a comfortable measure: center a ≤660pt column in whatever width we get.
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let side = max(Q.Space.page, (newSize.width - Q.Size.measure) / 2)
        if abs(textContainerInset.width - side) > 0.5 {
            textContainerInset = NSSize(width: side, height: Q.Space.xxl)
        }
    }
}

struct MarkdownTextView: NSViewRepresentable {
    @Binding var text: String
    let documentID: UUID
    @Binding var selection: EditorSelection
    let controller: EditorViewModel
    var onAction: (SelectionAction) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay

        // Explicit TextKit 1 stack: we rely on NSLayoutManager for selection geometry.
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        layout.addTextContainer(container)

        let tv = QuireTextView(frame: .zero, textContainer: container)
        tv.autoresizingMask = [.width]
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.textContainer?.widthTracksTextView = true
        tv.minSize = NSSize(width: 0, height: 0)
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.drawsBackground = false
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.isAutomaticQuoteSubstitutionEnabled = true
        tv.isAutomaticDashSubstitutionEnabled = true
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = true
        tv.usesFindBar = true
        tv.isIncrementalSearchingEnabled = true
        tv.insertionPointColor = EditorTheme.Colors.insertionPoint
        tv.selectedTextAttributes = [.backgroundColor: EditorTheme.Colors.selection]
        tv.typingAttributes = MarkdownStyler.baseAttributes
        tv.delegate = context.coordinator
        tv.onAction = onAction
        tv.setAccessibilityLabel("Texto do documento")
        tv.frame = NSRect(origin: .zero, size: scroll.contentSize)
        scroll.documentView = tv

        tv.string = text
        if let storage = tv.textStorage { MarkdownStyler.style(storage) }
        controller.textView = tv
        context.coordinator.currentDocument = documentID

        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(context.coordinator,
                                               selector: #selector(Coordinator.didScroll(_:)),
                                               name: NSView.boundsDidChangeNotification,
                                               object: scroll.contentView)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = scroll.documentView as? QuireTextView else { return }
        context.coordinator.parent = self
        tv.onAction = onAction
        controller.textView = tv
        // Switching documents (or external change): reload and reset undo.
        if context.coordinator.currentDocument != documentID || (tv.string != text && !context.coordinator.isEditing) {
            let switched = context.coordinator.currentDocument != documentID
            context.coordinator.currentDocument = documentID
            tv.string = text
            if let storage = tv.textStorage { MarkdownStyler.style(storage) }
            if switched {
                tv.undoManager?.removeAllActions()
                tv.setSelectedRange(NSRange(location: 0, length: 0))
                tv.scroll(.zero)
            }
        }
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MarkdownTextView
        var currentDocument: UUID?
        var isEditing = false

        init(_ parent: MarkdownTextView) { self.parent = parent }

        func textDidChange(_ note: Notification) {
            guard let tv = note.object as? NSTextView, let storage = tv.textStorage else { return }
            isEditing = true
            // Restyle without disturbing the selection or undo stack.
            let selected = tv.selectedRanges
            MarkdownStyler.style(storage)
            tv.selectedRanges = selected
            tv.typingAttributes = MarkdownStyler.baseAttributes
            parent.text = tv.string
            isEditing = false
        }

        func textViewDidChangeSelection(_ note: Notification) {
            guard let tv = note.object as? NSTextView else { return }
            report(tv)
        }

        @objc func didScroll(_ note: Notification) {
            guard let clip = note.object as? NSClipView, let tv = clip.documentView as? NSTextView else { return }
            report(tv)
        }

        private func report(_ tv: NSTextView) {
            let range = tv.selectedRange()
            guard range.length > 0,
                  let lm = tv.layoutManager, let tc = tv.textContainer,
                  let scroll = tv.enclosingScrollView else {
                Task { @MainActor [weak self] in
                    guard let self, self.parent.selection != .none else { return }
                    self.parent.selection = .none
                }
                return
            }
            let glyphs = lm.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            var rect = lm.boundingRect(forGlyphRange: glyphs, in: tc)
            rect.origin.x += tv.textContainerOrigin.x
            rect.origin.y += tv.textContainerOrigin.y
            let inScroll = tv.convert(rect, to: scroll)          // scroll view is not flipped
            let bottomY = scroll.bounds.height - inScroll.minY
            let anchor = CGPoint(x: max(inScroll.minX, tv.textContainerInset.width), y: bottomY)
            let text = (tv.string as NSString).substring(with: range)
            let value = EditorSelection(range: range, text: text, anchor: anchor)
            // Defer: selection can change while SwiftUI is mid-update (document switch).
            Task { @MainActor [weak self] in
                guard let self, self.parent.selection != value else { return }
                self.parent.selection = value
            }
        }
    }
}
