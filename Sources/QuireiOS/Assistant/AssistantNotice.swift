// The one neutral notice the assistant may show: offline beats demo, and neither pops up on its own.

import Foundation

enum AssistantNotice: Equatable {
    case demo, offline

    var text: String {
        switch self {
        case .demo: return "Modo demonstração. A IA não lê seu texto."
        case .offline: return "Sem conexão. A IA online volta sozinha."
        }
    }

    static func current(isDemo: Bool, usesNetwork: Bool, isOnline: Bool) -> AssistantNotice? {
        if usesNetwork && !isOnline { return .offline }
        return isDemo ? .demo : nil
    }
}
