import QuireAssistant
import SwiftUI

extension SelectionAction {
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
