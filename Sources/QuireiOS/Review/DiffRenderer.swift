// Turns a word diff into reading text: removed words struck through on terracotta, inserted words
// underlined on sage. Never color alone, so the change reads without color vision.

import QuireReview
import UIKit

@MainActor
enum DiffRenderer {
    static func render(original: String, revised: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for segment in WordDiff.diff(original, revised) {
            result.append(NSAttributedString(string: segment.text, attributes: attributes(for: segment.op)))
        }
        return result
    }

    /// Side by side: the original keeps what leaves (struck through), the proposal what enters (underlined).
    typealias Sides = (original: NSAttributedString, proposal: NSAttributedString)

    static func renderSides(original: String, revised: String) -> Sides {
        let left = NSMutableAttributedString()
        let right = NSMutableAttributedString()
        for segment in WordDiff.diff(original, revised) {
            if segment.op != .inserted {
                left.append(NSAttributedString(string: segment.text, attributes: attributes(for: segment.op)))
            }
            if segment.op != .removed {
                var marks = attributes(for: segment.op)
                if segment.op == .same { marks[.foregroundColor] = Theme.Color.pencil }
                right.append(NSAttributedString(string: segment.text, attributes: marks))
            }
        }
        return (left, right)
    }

    static func plain(_ text: String, color: UIColor) -> NSAttributedString {
        NSAttributedString(string: text, attributes: base(color: color))
    }

    nonisolated static func changeCount(original: String, revised: String) -> Int {
        var runs = 0
        var inChange = false
        for segment in WordDiff.diff(original, revised) {
            let changed = segment.op != .same
            if changed && !inChange { runs += 1 }
            inChange = changed
        }
        return runs
    }

    private static func base(color: UIColor) -> [NSAttributedString.Key: Any] {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = 1.45
        return [.font: Theme.Font.serifDiff, .foregroundColor: color, .paragraphStyle: style]
    }

    private static func attributes(for operation: WordDiff.Op) -> [NSAttributedString.Key: Any] {
        var attributes = base(color: Theme.Color.ink)
        switch operation {
        case .same:
            break
        case .removed:
            attributes[.foregroundColor] = Theme.Color.removed
            attributes[.backgroundColor] = Theme.Color.removedFill
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        case .inserted:
            attributes[.foregroundColor] = Theme.Color.inserted
            attributes[.backgroundColor] = Theme.Color.insertedFill
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        return attributes
    }
}
