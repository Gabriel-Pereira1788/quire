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
    @Published public var claudePathDraft: String
    @Published public var claudeConfigDirectoryDraft: String
    /// Result of "Testar": the account Claude Code is logged into, or why it can't run.
    @Published public private(set) var claudeCheck: ClaudeCheck?

    private let settings: any AISettingsStoring
    private let isOnDeviceAvailable: () -> Bool

    public init(settings: any AISettingsStoring,
                isOnDeviceAvailable: @escaping () -> Bool = { AIAdapterFactory.isOnDeviceAvailable }) {
        self.settings = settings
        self.isOnDeviceAvailable = isOnDeviceAvailable
        self.modelName = settings.model
        self.engine = settings.engine
        self.claudePathDraft = settings.claudePath ?? ""
        self.claudeConfigDirectoryDraft = settings.claudeConfigDirectory ?? ""
    }

    public enum ClaudeCheck: Equatable {
        case checking
        case ok(String)
        case failed(String)
    }

    public var engines: [AIEngine] { AIEngine.available }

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
        settings.claudePath = claudePathDraft
        settings.claudeConfigDirectory = claudeConfigDirectoryDraft
        apiKeyDraft = ""
        saved = true
    }

    #if os(macOS)
    /// Install locations found on this Mac, for a one-click pick.
    public var detectedClaudePaths: [String] { ClaudeCodeProvider.candidates() }

    /// Runs `claude auth status` with the drafted path and config directory, unsaved.
    public func checkClaude() async {
        claudeCheck = .checking
        guard ClaudeCodeProvider.isUsable(path: claudePathDraft) else {
            claudeCheck = .failed("Nenhum executável em “\(claudePathDraft)”.")
            return
        }
        let provider = ClaudeCodeProvider(executable: URL(fileURLWithPath: ClaudeCodeProvider.expand(claudePathDraft)),
                                          configDirectory: claudeConfigDirectoryDraft)
        do {
            claudeCheck = .ok(try await provider.accountDescription())
        } catch {
            claudeCheck = .failed(error.localizedDescription)
        }
    }
    #endif
}
