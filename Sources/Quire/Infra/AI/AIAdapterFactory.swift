import Foundation
import QuireDomain

/// Which engine answers AI requests. `automatic` prefers a configured online
/// provider, falls back to an available on-device model, then demo mode.
enum AIEngine: String, CaseIterable, Codable, Identifiable {
    case automatic, online, onDevice, demo
    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return "Automatic"
        case .online: return "Online (OpenRouter)"
        case .onDevice: return "On-device (Apple Intelligence)"
        case .demo: return "Demo mode"
        }
    }
}

/// Persisted AI configuration: which engine, which OpenRouter model, and the API key.
/// Pure settings storage — building the adapter is `AIAdapterFactory`'s job.
enum AISettings {
    static let defaultModel = "openrouter/auto"
    private static let modelKey = "ai.model"
    private static let engineKey = "ai.engine"
    private static let service = "app.quire.openrouter"

    static var model: String {
        get { UserDefaults.standard.string(forKey: modelKey) ?? defaultModel }
        set { UserDefaults.standard.set(newValue, forKey: modelKey) }
    }

    static var engine: AIEngine {
        get { UserDefaults.standard.string(forKey: engineKey).flatMap(AIEngine.init(rawValue:)) ?? .automatic }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: engineKey) }
    }

    /// Environment variable wins (handy for development), then Keychain.
    static var apiKey: String? {
        if let env = ProcessInfo.processInfo.environment["OPENROUTER_API_KEY"], !env.isEmpty { return env }
        return Keychain.read(service: service)
    }

    static func setAPIKey(_ key: String?) {
        if let key, !key.isEmpty { Keychain.write(key, service: service) } else { Keychain.delete(service: service) }
    }
}

/// Builds the active `AIProvider` from `AISettings`. This is the one place that
/// knows about concrete adapters — modules only ever see the `AIProvider` protocol.
enum AIAdapterFactory {
    static var isOnDeviceAvailable: Bool {
        if #available(macOS 26.0, *) { return FoundationModelsProvider.isAvailable }
        return false
    }

    static func make() -> AIProvider {
        switch AISettings.engine {
        case .demo:
            return DemoProvider()
        case .online:
            return onlineProvider() ?? DemoProvider()
        case .onDevice:
            return onDeviceProvider() ?? DemoProvider()
        case .automatic:
            return onlineProvider() ?? onDeviceProvider() ?? DemoProvider()
        }
    }

    private static func onlineProvider() -> AIProvider? {
        AISettings.apiKey.map { OpenRouterProvider(apiKey: $0, model: AISettings.model) }
    }

    private static func onDeviceProvider() -> AIProvider? {
        guard #available(macOS 26.0, *), FoundationModelsProvider.isAvailable else { return nil }
        return FoundationModelsProvider()
    }
}
