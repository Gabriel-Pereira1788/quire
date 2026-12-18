import Foundation
import QuireDomain

/// Builds the active `AIProvider` from an `AIConfiguration`. This is the one place that
/// knows about concrete adapters — modules only ever see the `AIProvider` protocol.
public struct AIAdapterFactory {
    private let configuration: any AIConfiguration
    private let session: URLSession
    private let onDeviceAvailability: () -> Bool

    public init(configuration: any AIConfiguration,
                session: URLSession = .shared,
                onDeviceAvailability: @escaping () -> Bool = { AIAdapterFactory.isOnDeviceAvailable }) {
        self.configuration = configuration
        self.session = session
        self.onDeviceAvailability = onDeviceAvailability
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
            return claudeCodeProvider() ?? onlineProvider() ?? onDeviceProvider() ?? DemoProvider()
        }
    }

    private func claudeCodeProvider() -> AIProvider? {
        #if os(macOS)
        guard let path = configuration.claudePath, ClaudeCodeProvider.isUsable(path: path) else { return nil }
        return ClaudeCodeProvider(executable: URL(fileURLWithPath: ClaudeCodeProvider.expand(path)),
                                  configDirectory: configuration.claudeConfigDirectory)
        #else
        return nil
        #endif
    }

    private func onlineProvider() -> AIProvider? {
        configuration.apiKey.map { OpenRouterProvider(apiKey: $0, model: configuration.model, session: session) }
    }

    private func onDeviceProvider() -> AIProvider? {
        onDeviceAvailability() ? FoundationModelsProvider() : nil
    }
}
