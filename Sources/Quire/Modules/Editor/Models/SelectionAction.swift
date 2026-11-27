import SwiftUI

enum SelectionAction: String, CaseIterable {
    case improve, develop, discuss, compare

    var title: String {
        switch self {
        case .improve: return "Improve writing"
        case .develop: return "Develop idea"
        case .discuss: return "Discuss in assistant"
        case .compare: return "Compare changes…"
        }
    }
    var symbol: String {
        switch self {
        case .improve: return "wand.and.stars"
        case .develop: return "arrow.up.and.down.text.horizontal"
        case .discuss: return "bubble.left"
        case .compare: return "rectangle.split.2x1"
        }
    }
    var key: KeyEquivalent {
        switch self {
        case .improve: return "i"
        case .develop: return "d"
        case .discuss: return "j"
        case .compare: return "r"
        }
    }
    var hint: String { "⌥⌘" + String(key.character).uppercased() }
}
