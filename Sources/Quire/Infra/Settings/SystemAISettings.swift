import Foundation
import QuireAI
import QuirePersistence

/// Where the OpenRouter API key lives. The app uses the Keychain; tests use a fake.
protocol APIKeyStoring {
    func read() -> String?
    func write(_ key: String)
    func delete()
}

struct KeychainAPIKeyStore: APIKeyStoring {
    private let service = "app.quire.openrouter"

    func read() -> String? { Keychain.read(service: service) }
    func write(_ key: String) { Keychain.write(key, service: service) }
    func delete() { Keychain.delete(service: service) }
}

/// AI configuration that can also be changed from Settings.
protocol AISettingsStoring: AIConfiguration {
    var engine: AIEngine { get nonmutating set }
    var model: String { get nonmutating set }
    var isKeyFromEnvironment: Bool { get }
    func setAPIKey(_ key: String?)
}

/// Persisted AI configuration: which engine, which OpenRouter model, and the API key.
/// Pure settings storage — building the adapter is `AIAdapterFactory`'s job.
struct SystemAISettings: AISettingsStoring {
    private static let modelKey = "ai.model"
    private static let engineKey = "ai.engine"

    private let defaults: UserDefaults
    private let keyStore: any APIKeyStoring
    private let environment: [String: String]

    init(defaults: UserDefaults = .standard,
         keyStore: any APIKeyStoring = KeychainAPIKeyStore(),
         environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.defaults = defaults
        self.keyStore = keyStore
        self.environment = environment
    }

    var model: String {
        get { defaults.string(forKey: Self.modelKey) ?? AIDefaults.model }
        nonmutating set { defaults.set(newValue, forKey: Self.modelKey) }
    }

    var engine: AIEngine {
        get { defaults.string(forKey: Self.engineKey).flatMap(AIEngine.init(rawValue:)) ?? .automatic }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.engineKey) }
    }

    var isKeyFromEnvironment: Bool { !(environment["OPENROUTER_API_KEY"] ?? "").isEmpty }

    /// Environment variable wins (handy for development), then Keychain.
    var apiKey: String? {
        if let env = environment["OPENROUTER_API_KEY"], !env.isEmpty { return env }
        return keyStore.read()
    }

    func setAPIKey(_ key: String?) {
        if let key, !key.isEmpty { keyStore.write(key) } else { keyStore.delete() }
    }
}
