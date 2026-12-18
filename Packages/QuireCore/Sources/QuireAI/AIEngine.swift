import Foundation

/// Which engine answers AI requests. `automatic` prefers Claude Code — the one set up on
/// this Mac, or on iOS the person's Mac through the relay — then a configured online
/// provider, then an available on-device model, then demo mode.
public enum AIEngine: String, CaseIterable, Codable, Identifiable, Sendable {
    case automatic, claudeCode, online, onDevice, demo
    public var id: String { rawValue }

    /// Every engine runs on both platforms. Claude Code is a command-line tool, so on iOS
    /// it is the Mac's: the request goes through quire-api to the `claude` logged in there.
    public static var available: [AIEngine] { allCases }

    public var title: String {
        switch self {
        case .automatic: return "Automático"
        case .claudeCode:
            #if os(macOS)
            return "Claude Code neste Mac"
            #else
            return "Claude Code do Mac"
            #endif
        case .online: return "Online com chave própria"
        case .onDevice: return "IA no aparelho"
        case .demo: return "Modo demonstração"
        }
    }

    public var summary: String {
        switch self {
        case .automatic:
            #if os(macOS)
            return "Usa o Claude Code quando está configurado, depois sua chave, a IA no aparelho e, por fim, o modo demonstração."
            #else
            return "Usa o Claude Code do seu Mac quando ele está conectado, depois sua chave, a IA no aparelho e, por fim, o modo demonstração."
            #endif
        case .claudeCode:
            #if os(macOS)
            return "Usa o claude instalado aqui, com o seu login e o seu plano. Sem chave de API."
            #else
            return "Usa o Claude Code do seu Mac, com o login e o plano de lá. O Mac precisa estar ligado, com o Quire aberto."
            #endif
        case .online: return "O trecho vai direto ao provedor da sua chave."
        case .onDevice: return "Funciona sem internet. Respostas mais curtas."
        case .demo: return "Respostas de exemplo. Nada sai do aparelho."
        }
    }
}

/// What the factory needs to know to pick an adapter. Read-only on purpose:
/// persisting these values is the app's concern, not this package's.
public protocol AIConfiguration {
    var engine: AIEngine { get }
    var model: String { get }
    var apiKey: String? { get }
    /// Path to the `claude` executable. `nil`/empty: Claude Code isn't set up.
    var claudePath: String? { get }
    /// `CLAUDE_CONFIG_DIR` for that executable — picks which Claude account/config it uses
    /// (e.g. `~/.claude-personal`). `nil`/empty: Claude Code's default (`~/.claude`).
    var claudeConfigDirectory: String? { get }
}

public extension AIConfiguration {
    var claudePath: String? { nil }
    var claudeConfigDirectory: String? { nil }
}

public enum AIDefaults {
    public static let model = "openrouter/auto"
}
