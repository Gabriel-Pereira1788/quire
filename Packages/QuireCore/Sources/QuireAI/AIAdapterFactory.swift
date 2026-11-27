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
        case .online:
            return onlineProvider() ?? DemoProvider()
        case .onDevice:
            return onDeviceProvider() ?? DemoProvider()
        case .automatic:
            return onlineProvider() ?? onDeviceProvider() ?? DemoProvider()
        }
    }

    private func onlineProvider() -> AIProvider? {
        configuration.apiKey.map { OpenRouterProvider(apiKey: $0, model: configuration.model, session: session) }
    }

    private func onDeviceProvider() -> AIProvider? {
        onDeviceAvailability() ? FoundationModelsProvider() : nil
    }
}
