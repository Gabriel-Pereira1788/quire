import QuireAssistant
import SwiftUI

extension SelectionAction {
    var key: KeyEquivalent {
        switch self {
        case .improve: return "1"
        case .develop: return "2"
        case .discuss: return "3"
        case .compare: return "4"
        }
    }

    var hint: String { "⌘" + String(key.character) }
}
