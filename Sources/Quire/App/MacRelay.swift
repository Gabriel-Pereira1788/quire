import Combine
import Foundation
import QuireAI
import QuireDomain
import QuireRelay
import QuireSettings
import QuireSync

/// Lets the iPhone use this Mac's Claude Code: owns the `RelayHost` and its on/off switch.
/// The iPhone's request runs here, with the `claude` and the login set up in Ajustes — the
/// subscription's token never leaves this Mac.
@MainActor
final class MacRelay: ObservableObject {
    @Published var enabled: Bool {
        didSet {
            defaults.set(enabled, forKey: Self.enabledKey)
            apply()
        }
    }
    @Published private(set) var statusText = "Desligado."

    private static let enabledKey = "relay.enabled"
    private static let deviceKey = "relay.deviceID"

    private let settings: any AISettingsStoring
    private let defaults: UserDefaults
    private var host: RelayHost?
    private var bag = Set<AnyCancellable>()

    init(settings: any AISettingsStoring, defaults: UserDefaults = .standard) {
        self.settings = settings
        self.defaults = defaults
        enabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? true
        guard let base = SyncController.bundledBaseURL() else {
            statusText = "Este build não tem servidor configurado."
            return
        }
        let keys = SyncController.defaultKeys()
        let host = RelayHost(baseURL: base, tokens: SessionTokens(api: SyncAPIClient(baseURL: base), keys: keys),
                             keys: keys, deviceID: Self.deviceID(in: defaults),
                             name: Host.current().localizedName ?? "Mac") { [weak self] system, messages in
            guard let claude = await self?.claude() else {
                throw AIError.remote("O Claude Code não está configurado neste Mac. Informe o caminho em Ajustes.")
            }
            return try await claude.completeReportingUsage(system: system, messages: messages)
        }
        host.$status.sink { [weak self] in self?.statusText = $0.text }.store(in: &bag)
        self.host = host
    }

    var onUsage: ((AIUsage) -> Void)? {
        get { host?.onUsage }
        set { host?.onUsage = newValue }
    }

    func apply() {
        guard let host else { return }
        if enabled { host.start() } else { host.stop() }
    }

    func report(_ usage: AIUsage?) {
        host?.report(usage)
    }

    /// Built per request, so a path changed in Ajustes counts from the next question on.
    private func claude() -> ClaudeCodeProvider? {
        guard let path = settings.claudePath, ClaudeCodeProvider.isUsable(path: path) else { return nil }
        return ClaudeCodeProvider(executable: URL(fileURLWithPath: ClaudeCodeProvider.expand(path)),
                                  configDirectory: settings.claudeConfigDirectory)
    }

    /// Stable per install: the server swaps an old connection from this Mac for a new one.
    private static func deviceID(in defaults: UserDefaults) -> UUID {
        if let stored = defaults.string(forKey: deviceKey).flatMap(UUID.init(uuidString:)) { return stored }
        let id = UUID()
        defaults.set(id.uuidString, forKey: deviceKey)
        return id
    }
}
