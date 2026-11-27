// Composition root: the only place that knows the concrete stores and settings.

import Foundation
import QuireAssistant
import QuireDocuments
import QuirePersistence
import QuireSettings

@MainActor
final class AppEnvironment {
    let library: DocumentListViewModel
    let assistant: AssistantViewModel
    let settings: any AISettingsStoring

    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppEnvironment {
        arguments.contains("-uitesting") ? makeUITesting() : AppEnvironment()
    }

    init(directory: URL? = nil, settings: any AISettingsStoring = SystemAISettings()) {
        self.settings = settings
        library = DocumentListViewModel(documents: DocumentRepository(directory: directory))
        assistant = AssistantViewModel(configuration: settings,
                                       conversations: ConversationRepository(directory: directory))
    }
}

extension AppEnvironment {
    /// Isolated storage and demo mode, so UI tests are deterministic and offline.
    static func makeUITesting() -> AppEnvironment {
        let suite = "quire.uitesting.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        let settings = SystemAISettings(defaults: defaults, keyStore: EphemeralKeyStore(), environment: [:])
        settings.engine = .demo
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return AppEnvironment(directory: directory, settings: settings)
    }
}

private final class EphemeralKeyStore: APIKeyStoring {
    private var key: String?
    func read() -> String? { key }
    func write(_ key: String) { self.key = key }
    func delete() { key = nil }
}
