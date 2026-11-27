import SwiftUI

/// What the editor knows about the current selection.
struct EditorSelection: Equatable {
    var range: NSRange
    var text: String
    /// Bottom-left of the selection in the editor's SwiftUI (top-left origin) coordinates.
    var anchor: CGPoint
    var isEmpty: Bool { range.length == 0 || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    static let none = EditorSelection(range: NSRange(location: 0, length: 0), text: "", anchor: .zero)
}
