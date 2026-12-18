import Foundation
import QuireAI
import QuirePersistence

/// Where the OpenRouter API key lives. The app uses the Keychain; tests use a fake.
public protocol APIKeyStoring {
    func read() -> String?
    func write(_ key: String)
    func delete()
}

public struct KeychainAPIKeyStore: APIKeyStoring {
    private let service = "app.quire.openrouter"

    public init() {}

    public func read() -> String? { Keychain.read(service: service) }
    public func write(_ key: String) { Keychain.write(key, service: service) }
    public func delete() { Keychain.delete(service: service) }
}

/// AI configuration that can also be changed from Settings.
public protocol AISettingsStoring: AIConfiguration {
    var engine: AIEngine { get nonmutating set }
    var model: String { get nonmutating set }
    var claudePath: String? { get nonmutating set }
    var claudeConfigDirectory: String? { get nonmutating set }
    var isKeyFromEnvironment: Bool { get }
    func setAPIKey(_ key: String?)
}

/// Persisted AI configuration: which engine, which OpenRouter model, and the API key.
/// Pure settings storage — building the adapter is `AIAdapterFactory`'s job.
public struct SystemAISettings: AISettingsStoring {
    private static let modelKey = "ai.model"
    private static let engineKey = "ai.engine"
    private static let claudePathKey = "ai.claude.path"
    private static let claudeConfigKey = "ai.claude.configDirectory"

    private let defaults: UserDefaults
    private let keyStore: any APIKeyStoring
    private let environment: [String: String]

    public init(defaults: UserDefaults = .standard,
                keyStore: any APIKeyStoring = KeychainAPIKeyStore(),
                environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.defaults = defaults
        self.keyStore = keyStore
        self.environment = environment
    }

    public var model: String {
        get { defaults.string(forKey: Self.modelKey) ?? AIDefaults.model }
        nonmutating set { defaults.set(newValue, forKey: Self.modelKey) }
    }

    public var engine: AIEngine {
        get { defaults.string(forKey: Self.engineKey).flatMap(AIEngine.init(rawValue:)) ?? .automatic }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.engineKey) }
    }

    public var claudePath: String? {
        get { defaults.string(forKey: Self.claudePathKey) }
        nonmutating set { store(newValue, forKey: Self.claudePathKey) }
    }

    public var claudeConfigDirectory: String? {
        get { defaults.string(forKey: Self.claudeConfigKey) }
        nonmutating set { store(newValue, forKey: Self.claudeConfigKey) }
    }

    private func store(_ value: String?, forKey key: String) {
        let trimmed = value?.trimmingCharacters(in: .whitespaces) ?? ""
        if trimmed.isEmpty { defaults.removeObject(forKey: key) } else { defaults.set(trimmed, forKey: key) }
    }

    public var isKeyFromEnvironment: Bool { !(environment["OPENROUTER_API_KEY"] ?? "").isEmpty }

    /// Environment variable wins (handy for development), then Keychain.
    public var apiKey: String? {
        if let env = environment["OPENROUTER_API_KEY"], !env.isEmpty { return env }
        return keyStore.read()
    }

    public func setAPIKey(_ key: String?) {
        if let key, !key.isEmpty { keyStore.write(key) } else { keyStore.delete() }
    }
}
