import AppKit
import QuireDesignTokens

/// Live Markdown styling for the editor.
///
/// The text storage always contains the literal Markdown — styling only
/// changes attributes, never characters — so the file on disk is exactly
/// what the user typed. Syntax marks are dimmed rather than hidden, and
/// heading/list marks hang into the left margin so the text column stays aligned.
@MainActor enum MarkdownStyler {

    private static let heading = try! NSRegularExpression(pattern: #"^(#{1,6})([ \t]+)(.*)$"#, options: .anchorsMatchLines)
    private static let bold = try! NSRegularExpression(pattern: #"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italic = try! NSRegularExpression(pattern: #"(?<![\*\w])([\*_])(?=\S)(.+?)(?<=\S)\1(?![\*\w])"#)
    private static let code = try! NSRegularExpression(pattern: #"`([^`\n]+)`"#)
    private static let link = try! NSRegularExpression(pattern: #"\[([^\]\n]+)\]\(([^)\s]+)\)"#)
    private static let listItem = try! NSRegularExpression(pattern: #"^([ \t]*)([-*+]|\d+\.)([ \t]+)"#, options: .anchorsMatchLines)
    private static let quote = try! NSRegularExpression(pattern: #"^(>[ \t]?)(.*)$"#, options: .anchorsMatchLines)

    static var baseParagraph: NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.lineHeightMultiple = Q.NSFonts.lineHeightMultiple
        p.paragraphSpacing = 10
        return p
    }

    static var baseAttributes: [NSAttributedString.Key: Any] {
        [.font: Q.NSFonts.body, .foregroundColor: Q.NSColors.prose, .paragraphStyle: baseParagraph]
    }

    static func style(_ storage: NSTextStorage) {
        let full = NSRange(location: 0, length: storage.length)
        let text = storage.string as NSString
        storage.beginEditing()
        storage.setAttributes(baseAttributes, range: full)

        heading.enumerateMatches(in: storage.string, range: full) { m, _, _ in
            guard let m else { return }
            let level = m.range(at: 1).length
            let font: NSFont = level == 1 ? Q.NSFonts.h1 : (level == 2 ? Q.NSFonts.h2 : Q.NSFonts.h3)
            let markerWidth = (text.substring(with: NSRange(location: m.range(at: 1).location,
                                                           length: m.range(at: 1).length + m.range(at: 2).length)) as NSString)
                .size(withAttributes: [.font: Q.NSFonts.syntax]).width
            let p = NSMutableParagraphStyle()
            p.lineHeightMultiple = 1.15
            p.paragraphSpacingBefore = level <= 2 ? 22 : 14
            p.paragraphSpacing = 8
            p.firstLineHeadIndent = -markerWidth   // hang the ## in the margin
            storage.addAttributes([.font: font, .foregroundColor: Q.NSColors.heading, .paragraphStyle: p], range: m.range)
            storage.addAttributes([.font: Q.NSFonts.syntax, .foregroundColor: Q.NSColors.syntax],
                                  range: NSRange(location: m.range(at: 1).location,
                                                 length: m.range(at: 1).length + m.range(at: 2).length))
        }

        listItem.enumerateMatches(in: storage.string, range: full) { m, _, _ in
            guard let m else { return }
            let lineRange = text.lineRange(for: m.range)
            let markerRange = NSRange(location: m.range(at: 2).location,
                                      length: m.range(at: 2).length + m.range(at: 3).length)
            let markerWidth = (text.substring(with: markerRange) as NSString)
                .size(withAttributes: [.font: Q.NSFonts.syntax]).width
            let indent = CGFloat(m.range(at: 1).length) * 12 + 24
            let p = NSMutableParagraphStyle()
            p.lineHeightMultiple = Q.NSFonts.lineHeightMultiple
            p.paragraphSpacing = 4
            p.firstLineHeadIndent = indent - markerWidth
            p.headIndent = indent
            storage.addAttribute(.paragraphStyle, value: p, range: lineRange)
            storage.addAttributes([.font: Q.NSFonts.syntax, .foregroundColor: Q.NSColors.syntax], range: markerRange)
        }

        quote.enumerateMatches(in: storage.string, range: full) { m, _, _ in
            guard let m else { return }
            storage.addAttributes([.font: Q.NSFonts.serif(Q.NSFonts.proseSize, italic: true),
                                   .foregroundColor: Q.NSColors.secondary], range: m.range(at: 2))
            storage.addAttributes([.font: Q.NSFonts.syntax, .foregroundColor: Q.NSColors.syntax], range: m.range(at: 1))
        }

        bold.enumerateMatches(in: storage.string, range: full) { m, _, _ in
            guard let m else { return }
            let size = (storage.attribute(.font, at: m.range.location, effectiveRange: nil) as? NSFont)?.pointSize ?? Q.NSFonts.proseSize
            storage.addAttributes([.font: Q.NSFonts.serif(size, weight: .semibold), .foregroundColor: Q.NSColors.heading],
                                  range: m.range(at: 2))
            dimDelimiters(storage, whole: m.range, inner: m.range(at: 2))
        }

        italic.enumerateMatches(in: storage.string, range: full) { m, _, _ in
            guard let m else { return }
            let current = storage.attribute(.font, at: m.range(at: 2).location, effectiveRange: nil) as? NSFont
            let size = current?.pointSize ?? Q.NSFonts.proseSize
            let isBold = current?.fontDescriptor.symbolicTraits.contains(.bold) ?? false
            storage.addAttribute(.font, value: Q.NSFonts.serif(size, weight: isBold ? .semibold : .regular, italic: true),
                                 range: m.range(at: 2))
            dimDelimiters(storage, whole: m.range, inner: m.range(at: 2))
        }

        code.enumerateMatches(in: storage.string, range: full) { m, _, _ in
            guard let m else { return }
            storage.addAttributes([.font: Q.NSFonts.code, .backgroundColor: Q.NSColors.codeFill], range: m.range)
            dimDelimiters(storage, whole: m.range, inner: m.range(at: 1))
        }

        link.enumerateMatches(in: storage.string, range: full) { m, _, _ in
            guard let m else { return }
            let url = text.substring(with: m.range(at: 2))
            storage.addAttributes([.foregroundColor: Q.NSColors.link,
                                   .underlineStyle: NSUnderlineStyle.single.rawValue,
                                   .underlineColor: Q.NSColors.link.withAlphaComponent(0.45),
                                   .toolTip: url], range: m.range(at: 1))
            // "[", "](url)" are syntax.
            storage.addAttribute(.foregroundColor, value: Q.NSColors.syntax,
                                 range: NSRange(location: m.range.location, length: 1))
            let tailStart = m.range(at: 1).location + m.range(at: 1).length
            storage.addAttributes([.foregroundColor: Q.NSColors.syntax, .font: Q.NSFonts.mono(13)],
                                  range: NSRange(location: tailStart, length: m.range.location + m.range.length - tailStart))
        }

        storage.endEditing()
    }

    private static func dimDelimiters(_ storage: NSTextStorage, whole: NSRange, inner: NSRange) {
        let lead = NSRange(location: whole.location, length: inner.location - whole.location)
        let trailStart = inner.location + inner.length
        let trail = NSRange(location: trailStart, length: whole.location + whole.length - trailStart)
        for r in [lead, trail] where r.length > 0 {
            storage.addAttribute(.foregroundColor, value: Q.NSColors.syntax, range: r)
        }
    }
}
