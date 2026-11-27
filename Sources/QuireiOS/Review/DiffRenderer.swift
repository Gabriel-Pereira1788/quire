// Turns a word diff into styled text: removed words struck through, inserted words highlighted.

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

    private static func attributes(for operation: WordDiff.Op) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: Theme.Font.serif,
            .foregroundColor: Theme.Color.textPrimary
        ]
        switch operation {
        case .same:
            break
        case .removed:
            attributes[.foregroundColor] = Theme.Color.removedText
            attributes[.backgroundColor] = Theme.Color.removedFill
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        case .inserted:
            attributes[.foregroundColor] = Theme.Color.insertedText
            attributes[.backgroundColor] = Theme.Color.insertedFill
        }
        return attributes
    }
}
