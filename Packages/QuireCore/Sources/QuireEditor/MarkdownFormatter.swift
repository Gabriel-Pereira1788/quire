// Turns a formatting button (bold, list, link…) into one text edit. Pure, so both apps share it
// and it can be tested without a text view.

import Foundation

public enum MarkdownFormat: Sendable {
    case heading, bold, italic, list, link
}

public struct TextEdit: Equatable, Sendable {
    public var range: NSRange
    public var replacement: String
    public var selection: NSRange
}

public enum MarkdownFormatter {
    public static func edit(_ format: MarkdownFormat, in text: String, selection: NSRange) -> TextEdit {
        let source = text as NSString
        let safe = NSRange(location: min(selection.location, source.length),
                           length: min(selection.length, max(0, source.length - selection.location)))
        switch format {
        case .bold: return wrap(source, safe, marker: "**")
        case .italic: return wrap(source, safe, marker: "*")
        case .heading: return heading(source, safe)
        case .list: return list(source, safe)
        case .link: return link(source, safe)
        }
    }

    private static func wrap(_ source: NSString, _ selection: NSRange, marker: String) -> TextEdit {
        let size = (marker as NSString).length
        let selected = source.substring(with: selection)
        if selection.length == 0 {
            return TextEdit(range: selection, replacement: marker + marker,
                            selection: NSRange(location: selection.location + size, length: 0))
        }
        if selected.count >= size * 2, selected.hasPrefix(marker), selected.hasSuffix(marker) {
            let inner = String(selected.dropFirst(marker.count).dropLast(marker.count))
            return TextEdit(range: selection, replacement: inner,
                            selection: NSRange(location: selection.location, length: (inner as NSString).length))
        }
        if isSurrounded(source, selection, by: marker) {
            let outer = NSRange(location: selection.location - size, length: selection.length + size * 2)
            return TextEdit(range: outer, replacement: selected,
                            selection: NSRange(location: outer.location, length: selection.length))
        }
        return TextEdit(range: selection, replacement: marker + selected + marker,
                        selection: NSRange(location: selection.location + size, length: selection.length))
    }

    private static func isSurrounded(_ source: NSString, _ selection: NSRange, by marker: String) -> Bool {
        let size = (marker as NSString).length
        let start = selection.location - size
        let end = NSMaxRange(selection)
        guard start >= 0, end + size <= source.length else { return false }
        guard source.substring(with: NSRange(location: start, length: size)) == marker,
              source.substring(with: NSRange(location: end, length: size)) == marker else { return false }
        guard marker == "*" else { return true }
        let before = start > 0 ? source.substring(with: NSRange(location: start - 1, length: 1)) : ""
        let after = end + size < source.length ? source.substring(with: NSRange(location: end + size, length: 1)) : ""
        return before != "*" && after != "*"
    }

    private static func heading(_ source: NSString, _ selection: NSRange) -> TextEdit {
        var line = source.lineRange(for: NSRange(location: selection.location, length: 0))
        if line.length > 0, source.substring(with: NSRange(location: NSMaxRange(line) - 1, length: 1)) == "\n" {
            line.length -= 1
        }
        let content = source.substring(with: line)
        let level = content.prefix(while: { $0 == "#" }).count
        let hasMarker = level > 0 && content.dropFirst(level).hasPrefix(" ")
        let body = hasMarker ? String(content.dropFirst(level + 1)) : content
        let next = hasMarker ? (level >= 3 ? 0 : level + 1) : 1
        let prefix = next == 0 ? "" : String(repeating: "#", count: next) + " "
        let delta = (prefix as NSString).length - (content as NSString).length + (body as NSString).length
        let caret = max(line.location, selection.location + delta)
        return TextEdit(range: line, replacement: prefix + body,
                        selection: NSRange(location: caret, length: selection.length))
    }

    private static func list(_ source: NSString, _ selection: NSRange) -> TextEdit {
        var block = source.lineRange(for: selection)
        let endsWithNewline = block.length > 0
            && source.substring(with: NSRange(location: NSMaxRange(block) - 1, length: 1)) == "\n"
        if endsWithNewline { block.length -= 1 }
        let lines = source.substring(with: block).components(separatedBy: "\n")
        let marked = lines.filter { !$0.isEmpty }
        let allMarked = !marked.isEmpty && marked.allSatisfy { $0.hasPrefix("- ") }
        let result = lines.map { line -> String in
            if allMarked { return line.hasPrefix("- ") ? String(line.dropFirst(2)) : line }
            return line.hasPrefix("- ") ? line : "- " + line
        }
        let replacement = result.joined(separator: "\n")
        let delta = (replacement as NSString).length - block.length
        let newSelection = selection.length == 0
            ? NSRange(location: max(block.location, selection.location + (allMarked ? -2 : 2)), length: 0)
            : NSRange(location: block.location, length: block.length + delta)
        return TextEdit(range: block, replacement: replacement, selection: newSelection)
    }

    private static func link(_ source: NSString, _ selection: NSRange) -> TextEdit {
        let label = source.substring(with: selection)
        let labelSize = (label as NSString).length
        return TextEdit(range: selection, replacement: "[\(label)](url)",
                        selection: NSRange(location: selection.location + labelSize + 3, length: 3))
    }
}
