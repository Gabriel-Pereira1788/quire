import Foundation
import QuireDomain

/// Builds the active `AIProvider` from an `AIConfiguration`. This is the one place that
/// knows about concrete adapters — modules only ever see the `AIProvider` protocol.
public struct AIAdapterFactory {
    private let configuration: any AIConfiguration
    private let session: URLSession
    private let onDeviceAvailability: () -> Bool
    private let remoteClaude: (() -> AIProvider?)?

    /// `remoteClaude` is the Mac's Claude Code reached through the relay. Injected because
    /// the relay lives in a module above this one; on macOS it is ignored.
    public init(configuration: any AIConfiguration,
                session: URLSession = .shared,
                onDeviceAvailability: @escaping () -> Bool = { AIAdapterFactory.isOnDeviceAvailable },
                remoteClaude: (() -> AIProvider?)? = nil) {
        self.configuration = configuration
        self.session = session
        self.onDeviceAvailability = onDeviceAvailability
        self.remoteClaude = remoteClaude
    }

    public static var isOnDeviceAvailable: Bool { FoundationModelsProvider.isAvailable }

    public func make() -> AIProvider {
        switch configuration.engine {
        case .demo:
            return DemoProvider()
        case .claudeCode:
            return claudeCodeProvider() ?? DemoProvider()
        case .online:
            return onlineProvider() ?? DemoProvider()
        case .onDevice:
            return onDeviceProvider() ?? DemoProvider()
        case .automatic:
            #if os(macOS)
            return claudeCodeProvider() ?? onlineProvider() ?? onDeviceProvider() ?? DemoProvider()
            #else
            let local = onlineProvider() ?? onDeviceProvider()
            guard let mac = claudeCodeProvider() else { return local ?? DemoProvider() }
            // Never fall back to demo silently: with nothing else set up, a Mac that is off
            // is an error the author sees, not invented answers.
            return local.map { FallbackProvider(primary: mac, fallback: $0) } ?? mac
            #endif
        }
    }

    private func claudeCodeProvider() -> AIProvider? {
        #if os(macOS)
        guard let path = configuration.claudePath, ClaudeCodeProvider.isUsable(path: path) else { return nil }
        return ClaudeCodeProvider(executable: URL(fileURLWithPath: ClaudeCodeProvider.expand(path)),
                                  configDirectory: configuration.claudeConfigDirectory)
        #else
        return remoteClaude?()
        #endif
    }

    private func onlineProvider() -> AIProvider? {
        configuration.apiKey.map { OpenRouterProvider(apiKey: $0, model: configuration.model, session: session) }
    }

    private func onDeviceProvider() -> AIProvider? {
        onDeviceAvailability() ? FoundationModelsProvider() : nil
    }
}
