// What the author can ask the assistant to do with a selected passage.

import Foundation

public enum SelectionAction: String, CaseIterable, Sendable {
    case improve, develop, discuss, compare

    public var title: String {
        switch self {
        case .improve: return "Improve writing"
        case .develop: return "Develop idea"
        case .discuss: return "Discuss in assistant"
        case .compare: return "Compare changes…"
        }
    }

    public var symbol: String {
        switch self {
        case .improve: return "wand.and.stars"
        case .develop: return "arrow.up.and.down.text.horizontal"
        case .discuss: return "bubble.left"
        case .compare: return "rectangle.split.2x1"
        }
    }
}
