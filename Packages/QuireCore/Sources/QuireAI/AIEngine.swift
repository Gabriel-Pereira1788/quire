import Foundation

/// Which engine answers AI requests. `automatic` prefers a configured online
/// provider, falls back to an available on-device model, then demo mode.
public enum AIEngine: String, CaseIterable, Codable, Identifiable, Sendable {
    case automatic, online, onDevice, demo
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .automatic: return "Automático"
        case .online: return "Online (OpenRouter)"
        case .onDevice: return "No aparelho (Apple Intelligence)"
        case .demo: return "Modo demonstração"
        }
    }
}

/// What the factory needs to know to pick an adapter. Read-only on purpose:
/// persisting these values is the app's concern, not this package's.
public protocol AIConfiguration {
    var engine: AIEngine { get }
    var model: String { get }
    var apiKey: String? { get }
}

public enum AIDefaults {
    public static let model = "openrouter/auto"
}
