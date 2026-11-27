// What the author can ask the assistant to do with a selected passage.

import Foundation

public enum SelectionAction: String, CaseIterable, Sendable {
    case improve, develop, discuss, compare

    public var title: String {
        switch self {
        case .improve: return "Melhorar"
        case .develop: return "Desenvolver"
        case .discuss: return "Discutir"
        case .compare: return "Comparar"
        }
    }

    public var symbol: String {
        switch self {
        case .improve: return "pencil"
        case .develop: return "arrow.up.and.down"
        case .discuss: return "text.bubble"
        case .compare: return "rectangle.split.2x1"
        }
    }
}
