import Foundation
import QuirePersistence

/// The bearer token quire-api gives this device for its account key, cached in the Keychain.
/// Sync and the assistant relay share it, so a device holds one session, not one per feature.
public struct SessionTokens: Sendable {
    public static let defaultService = "app.quire.sync.token"

    private let api: SyncAPIClient
    private let keys: any AccountKeyProviding
    private let service: String

    public init(api: SyncAPIClient, keys: any AccountKeyProviding, service: String = SessionTokens.defaultService) {
        self.api = api
        self.keys = keys
        self.service = service
    }

    /// The cached token, or a fresh session when there is none.
    public func current() async throws -> String {
        if let token = Keychain.read(service: service) { return token }
        let token = try await api.createSession(accountKey: try await keys.accountKey())
        Keychain.write(token, service: service)
        return token
    }

    /// Forgets a token the server refused, so the next `current()` opens a new session.
    public func discard() {
        Keychain.delete(service: service)
    }
}
