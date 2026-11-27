import Foundation
import QuireAI

/// Draft state for the Settings window. The view stays thin: it reads and writes
/// through this view model instead of touching persistence directly.
@MainActor
public final class SettingsViewModel: ObservableObject {
    @Published public var apiKeyDraft = ""
    @Published public var modelName: String
    @Published public var engine: AIEngine
    @Published public var saved = false

    private let settings: any AISettingsStoring
    private let isOnDeviceAvailable: () -> Bool

    public init(settings: any AISettingsStoring,
                isOnDeviceAvailable: @escaping () -> Bool = { AIAdapterFactory.isOnDeviceAvailable }) {
        self.settings = settings
        self.isOnDeviceAvailable = isOnDeviceAvailable
        self.modelName = settings.model
        self.engine = settings.engine
    }

    public var envKeyPresent: Bool { settings.isKeyFromEnvironment }
    public var hasStoredKey: Bool { settings.apiKey != nil }
    public var onDeviceAvailable: Bool { isOnDeviceAvailable() }

    /// Applies and persists the engine choice immediately — this is a selector, not a
    /// draft field like the API key, so it shouldn't wait on the shared "Save" button.
    public func applyEngine(_ newEngine: AIEngine) {
        engine = newEngine
        settings.engine = newEngine
    }

    public func removeKey() {
        settings.setAPIKey(nil)
        apiKeyDraft = ""
    }

    public func save() {
        if !apiKeyDraft.isEmpty { settings.setAPIKey(apiKeyDraft) }
        settings.model = modelName.isEmpty ? AIDefaults.model : modelName
        settings.engine = engine
        apiKeyDraft = ""
        saved = true
    }
}
