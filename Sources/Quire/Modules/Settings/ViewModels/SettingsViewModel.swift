import Foundation
import QuireAI

/// Draft state for the Settings window. The view stays thin: it reads and writes
/// through this view model instead of touching persistence directly.
@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var apiKeyDraft = ""
    @Published var modelName: String
    @Published var engine: AIEngine
    @Published var saved = false

    private let settings: any AISettingsStoring
    private let isOnDeviceAvailable: () -> Bool

    init(settings: any AISettingsStoring = SystemAISettings(),
         isOnDeviceAvailable: @escaping () -> Bool = { AIAdapterFactory.isOnDeviceAvailable }) {
        self.settings = settings
        self.isOnDeviceAvailable = isOnDeviceAvailable
        self.modelName = settings.model
        self.engine = settings.engine
    }

    var envKeyPresent: Bool { settings.isKeyFromEnvironment }
    var hasStoredKey: Bool { settings.apiKey != nil }
    var onDeviceAvailable: Bool { isOnDeviceAvailable() }

    /// Applies and persists the engine choice immediately — this is a selector, not a
    /// draft field like the API key, so it shouldn't wait on the shared "Save" button.
    func applyEngine(_ newEngine: AIEngine) {
        engine = newEngine
        settings.engine = newEngine
    }

    func removeKey() {
        settings.setAPIKey(nil)
        apiKeyDraft = ""
    }

    func save() {
        if !apiKeyDraft.isEmpty { settings.setAPIKey(apiKeyDraft) }
        settings.model = modelName.isEmpty ? AIDefaults.model : modelName
        settings.engine = engine
        apiKeyDraft = ""
        saved = true
    }
}
