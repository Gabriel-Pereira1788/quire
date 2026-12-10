#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif
import os

/// Live Markdown styling for the editor.
///
/// The text storage always contains the literal Markdown — styling only
/// changes attributes, never characters — so the file on disk is exactly
/// what the user typed. Syntax marks are dimmed rather than hidden, and
/// heading/list marks hang into the left margin so the text column stays aligned.
@MainActor public enum MarkdownStyler {
    /// `style(_:)` runs on every keystroke (`textViewDidChange`), re-scanning the whole
    /// document with seven regex passes — the one hot path in the editor where an
    /// accidental O(n²) step would show up first as typing lag. Signposts let Instruments
    /// (Time Profiler / os_signpost template) show exactly which pass grew, instead of a
    /// single opaque "styling" bucket.
    private static let signposter = OSSignposter(subsystem: "com.quire.editor", category: "MarkdownStyler")
    private static let heading = makeRegex(#"^(#{1,6})([ \t]+)(.*)$"#, options: .anchorsMatchLines)
    private static let bold = makeRegex(#"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italic = makeRegex(#"(?<![\*\w])([\*_])(?![\s\*_])(.+?)(?<=\S)\1(?![\*\w])"#)
    private static let code = makeRegex(#"`([^`\n]+)`"#)
    private static let link = makeRegex(#"\[([^\]\n]+)\]\(([^)\s]+)\)"#)
    private static let listItem = makeRegex(#"^([ \t]*)([-*+]|\d+\.)([ \t]+)"#, options: .anchorsMatchLines)
    private static let quote = makeRegex(#"^(>[ \t]?)(.*)$"#, options: .anchorsMatchLines)

    /// The patterns are compile-time constants, so a failure here is a programming error.
    private static func makeRegex(_ pattern: String, options: NSRegularExpression.Options = []) -> NSRegularExpression {
        do {
            return try NSRegularExpression(pattern: pattern, options: options)
        } catch {
            fatalError("Invalid Markdown pattern \(pattern): \(error)")
        }
    }

    public static var baseParagraph: NSParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineHeightMultiple = EditorTheme.Fonts.lineHeightMultiple
        paragraph.paragraphSpacing = 10
        return paragraph
    }

    public static var baseAttributes: [NSAttributedString.Key: Any] {
        [.font: EditorTheme.Fonts.body, .foregroundColor: EditorTheme.Colors.prose, .paragraphStyle: baseParagraph]
    }

    public static func style(_ storage: NSTextStorage) {
        let state = signposter.beginInterval("style", id: signposter.makeSignpostID())
        defer { signposter.endInterval("style", state) }
        let full = NSRange(location: 0, length: storage.length)
        let text = storage.string as NSString
        storage.beginEditing()
        storage.setAttributes(baseAttributes, range: full)
        signpost("heading") { styleHeading(storage, text: text, full: full) }
        signpost("listItem") { styleListItem(storage, text: text, full: full) }
        signpost("quote") { styleQuote(storage, text: text, full: full) }
        signpost("bold") { styleBold(storage, text: text, full: full) }
        signpost("italic") { styleItalic(storage, text: text, full: full) }
        signpost("code") { styleCode(storage, text: text, full: full) }
        signpost("link") { styleLink(storage, text: text, full: full) }
        storage.endEditing()
    }

    private static func signpost(_ name: StaticString, _ body: () -> Void) {
        let state = signposter.beginInterval(name, id: signposter.makeSignpostID())
        body()
        signposter.endInterval(name, state)
    }

    private static func styleHeading(_ storage: NSTextStorage, text: NSString, full: NSRange) {
        heading.enumerateMatches(in: storage.string, range: full) { match, _, _ in
            guard let match else { return }
            let level = match.range(at: 1).length
            let font: PlatformFont = level == 1 ? EditorTheme.Fonts.h1 : (level == 2 ? EditorTheme.Fonts.h2 : EditorTheme.Fonts.h3)
            let markerWidth = (text.substring(with: NSRange(location: match.range(at: 1).location,
                                                           length: match.range(at: 1).length + match.range(at: 2).length)) as NSString)
                .size(withAttributes: [.font: EditorTheme.Fonts.syntax]).width
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineHeightMultiple = 1.15
            paragraph.paragraphSpacingBefore = level <= 2 ? 22 : 14
            paragraph.paragraphSpacing = 8
            paragraph.firstLineHeadIndent = -markerWidth   // hang the ## in the margin
            storage.addAttributes([.font: font, .foregroundColor: EditorTheme.Colors.heading, .paragraphStyle: paragraph], range: match.range)
            storage.addAttributes([.font: EditorTheme.Fonts.syntax, .foregroundColor: EditorTheme.Colors.syntax],
                                  range: NSRange(location: match.range(at: 1).location,
                                                 length: match.range(at: 1).length + match.range(at: 2).length))
        }
    }

    private static func styleListItem(_ storage: NSTextStorage, text: NSString, full: NSRange) {
        listItem.enumerateMatches(in: storage.string, range: full) { match, _, _ in
            guard let match else { return }
            let lineRange = text.lineRange(for: match.range)
            let markerRange = NSRange(location: match.range(at: 2).location,
                                      length: match.range(at: 2).length + match.range(at: 3).length)
            let markerWidth = (text.substring(with: markerRange) as NSString)
                .size(withAttributes: [.font: EditorTheme.Fonts.syntax]).width
            let indent = CGFloat(match.range(at: 1).length) * 12 + 24
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineHeightMultiple = EditorTheme.Fonts.lineHeightMultiple
            paragraph.paragraphSpacing = 4
            paragraph.firstLineHeadIndent = indent - markerWidth
            paragraph.headIndent = indent
            storage.addAttribute(.paragraphStyle, value: paragraph, range: lineRange)
            storage.addAttributes([.font: EditorTheme.Fonts.syntax, .foregroundColor: EditorTheme.Colors.syntax], range: markerRange)
        }
    }

    private static func styleQuote(_ storage: NSTextStorage, text: NSString, full: NSRange) {
        quote.enumerateMatches(in: storage.string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttributes([.font: EditorTheme.Fonts.serif(EditorTheme.Fonts.proseSize, italic: true),
                                   .foregroundColor: EditorTheme.Colors.secondary], range: match.range(at: 2))
            storage.addAttributes([.font: EditorTheme.Fonts.syntax, .foregroundColor: EditorTheme.Colors.syntax], range: match.range(at: 1))
        }
    }

    private static func styleBold(_ storage: NSTextStorage, text: NSString, full: NSRange) {
        bold.enumerateMatches(in: storage.string, range: full) { match, _, _ in
            guard let match else { return }
            let size = (storage.attribute(.font, at: match.range.location, effectiveRange: nil) as? PlatformFont)?.pointSize ?? EditorTheme.Fonts.proseSize
            storage.addAttributes([.font: EditorTheme.Fonts.serif(size, weight: .semibold), .foregroundColor: EditorTheme.Colors.heading],
                                  range: match.range(at: 2))
            dimDelimiters(storage, whole: match.range, inner: match.range(at: 2))
        }
    }

    private static func styleItalic(_ storage: NSTextStorage, text: NSString, full: NSRange) {
        italic.enumerateMatches(in: storage.string, range: full) { match, _, _ in
            guard let match else { return }
            let current = storage.attribute(.font, at: match.range(at: 2).location, effectiveRange: nil) as? PlatformFont
            let size = current?.pointSize ?? EditorTheme.Fonts.proseSize
            let isBold = current?.isBold ?? false
            storage.addAttribute(.font, value: EditorTheme.Fonts.serif(size, weight: isBold ? .semibold : .regular, italic: true),
                                 range: match.range(at: 2))
            dimDelimiters(storage, whole: match.range, inner: match.range(at: 2))
        }
    }

    private static func styleCode(_ storage: NSTextStorage, text: NSString, full: NSRange) {
        code.enumerateMatches(in: storage.string, range: full) { match, _, _ in
            guard let match else { return }
            storage.addAttributes([.font: EditorTheme.Fonts.code, .backgroundColor: EditorTheme.Colors.codeFill], range: match.range)
            dimDelimiters(storage, whole: match.range, inner: match.range(at: 1))
        }
    }

    private static func styleLink(_ storage: NSTextStorage, text: NSString, full: NSRange) {
        link.enumerateMatches(in: storage.string, range: full) { match, _, _ in
            guard let match else { return }
            let url = text.substring(with: match.range(at: 2))
            var linkAttributes: [NSAttributedString.Key: Any] = [
                .foregroundColor: EditorTheme.Colors.link,
                .underlineStyle: NSUnderlineStyle.single.rawValue,
                .underlineColor: EditorTheme.Colors.link.withAlphaComponent(0.45)
            ]
            #if os(macOS)
            linkAttributes[.toolTip] = url
            #endif
            storage.addAttributes(linkAttributes, range: match.range(at: 1))
            // "[", "](url)" are syntax.
            storage.addAttribute(.foregroundColor, value: EditorTheme.Colors.syntax,
                                 range: NSRange(location: match.range.location, length: 1))
            let tailStart = match.range(at: 1).location + match.range(at: 1).length
            storage.addAttributes([.foregroundColor: EditorTheme.Colors.syntax, .font: EditorTheme.Fonts.mono(13)],
                                  range: NSRange(location: tailStart, length: match.range.location + match.range.length - tailStart))
        }
    }

    private static func dimDelimiters(_ storage: NSTextStorage, whole: NSRange, inner: NSRange) {
        let lead = NSRange(location: whole.location, length: inner.location - whole.location)
        let trailStart = inner.location + inner.length
        let trail = NSRange(location: trailStart, length: whole.location + whole.length - trailStart)
        for edge in [lead, trail] where edge.length > 0 {
            storage.addAttribute(.foregroundColor, value: EditorTheme.Colors.syntax, range: edge)
        }
    }
}
