import Foundation

/// Draft state for the Settings window, backed by `AISettings`/`AIAdapterFactory`.
/// The view stays thin: it reads/writes through this view model instead of the
/// Infra/AI statics directly.
@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var apiKeyDraft = ""
    @Published var modelName = AISettings.model
    @Published var engine = AISettings.engine
    @Published var saved = false

    var envKeyPresent: Bool {
        !(ProcessInfo.processInfo.environment["OPENROUTER_API_KEY"] ?? "").isEmpty
    }

    var hasStoredKey: Bool { AISettings.apiKey != nil }
    var onDeviceAvailable: Bool { AIAdapterFactory.isOnDeviceAvailable }

    /// Applies and persists the engine choice immediately — this is a selector, not a
    /// draft field like the API key, so it shouldn't wait on the shared "Save" button.
    func applyEngine(_ newEngine: AIEngine) {
        engine = newEngine
        AISettings.engine = newEngine
    }

    func removeKey() {
        AISettings.setAPIKey(nil)
        apiKeyDraft = ""
    }

    func save() {
        if !apiKeyDraft.isEmpty { AISettings.setAPIKey(apiKeyDraft) }
        AISettings.model = modelName.isEmpty ? AISettings.defaultModel : modelName
        AISettings.engine = engine
        apiKeyDraft = ""
        saved = true
    }
}
