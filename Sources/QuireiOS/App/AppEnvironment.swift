// Composition root: the only place that knows the concrete stores and settings.

import Foundation
import QuireDomain
import QuireAssistant
import QuireDocuments
import QuirePersistence
import QuireRelay
import QuireSettings
import QuireSync
import UIKit

@MainActor
final class AppEnvironment {
    let library: DocumentListViewModel
    let assistant: AssistantViewModel
    let settings: any AISettingsStoring
    /// `nil` in UI tests: they stay offline and isolated.
    let sync: SyncController?

    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppEnvironment {
        arguments.contains("-uitesting") ? makeUITesting() : AppEnvironment()
    }

    init(directory: URL? = nil, settings: any AISettingsStoring = SystemAISettings(), syncs: Bool = true) {
        self.settings = settings
        let repository = DocumentRepository(directory: directory)
        library = DocumentListViewModel(documents: repository)
        assistant = AssistantViewModel(configuration: settings,
                                       conversations: ConversationRepository(directory: directory),
                                       remoteClaude: syncs ? Self.macClaude() : nil)
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        sync = syncs ? SyncController(library: library, directory: repository.directory, deviceName: device) : nil
        sync?.apply()
    }
}

extension AppEnvironment {
    /// The Mac's Claude Code through quire-api, built fresh for each provider reload.
    static func macClaude() -> (() -> AIProvider?)? {
        guard let base = SyncController.bundledBaseURL() else { return nil }
        return {
            let keys = SyncController.defaultKeys()
            return RemoteClaudeProvider(baseURL: base, tokens: SessionTokens(api: SyncAPIClient(baseURL: base), keys: keys),
                                        keys: keys)
        }
    }

    /// Isolated storage and demo mode, so UI tests are deterministic and offline.
    static func makeUITesting() -> AppEnvironment {
        let suite = "quire.uitesting.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        let settings = SystemAISettings(defaults: defaults, keyStore: EphemeralKeyStore(), environment: [:])
        settings.engine = .demo
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return AppEnvironment(directory: directory, settings: settings, syncs: false)
    }
}

private final class EphemeralKeyStore: APIKeyStoring {
    private var key: String?
    func read() -> String? { key }
    func write(_ key: String) { self.key = key }
    func delete() { key = nil }
}
