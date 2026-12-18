import CloudKit
import Foundation
import QuirePersistence
import Security

/// Where the device gets the secret that names this person's sync account. Every device
/// signed in to the same Apple ID must get the same key — without a login screen.
public protocol AccountKeyProviding: Sendable {
    func accountKey() async throws -> String
}

/// The key lives in the person's private CloudKit database, readable only by their Apple ID
/// on their devices. The first device creates it with a save that fails if the record
/// already exists, so two devices starting at once still end up with one key — a guarantee
/// the iCloud Keychain can't give. A local Keychain copy keeps sync working offline.
public struct CloudKitAccountKeyStore: AccountKeyProviding {
    public static let containerIdentifier = "iCloud.com.quire.shared"
    private static let recordType = "QuireAccount"
    private static let recordName = "account-key"
    private static let field = "key"
    private static let cacheService = "app.quire.sync.accountKey"

    private let containerIdentifier: String

    public init(containerIdentifier: String = CloudKitAccountKeyStore.containerIdentifier) {
        self.containerIdentifier = containerIdentifier
    }

    public func accountKey() async throws -> String {
        if let cached = Keychain.read(service: Self.cacheService) { return cached }
        // CKContainer traps (uncatchable) when the build lacks the iCloud entitlement, e.g.
        // an unsigned development build: check first and explain instead of crashing.
        guard Self.hasCloudKitEntitlement(for: containerIdentifier) else {
            throw SyncError.notConfigured("Este build não tem o iCloud habilitado. Assine com o time do Quire "
                + "ou use QUIRE_ACCOUNT_KEY para testar.")
        }
        let container = CKContainer(identifier: containerIdentifier)
        guard try await container.accountStatus() == .available else {
            throw SyncError.notConfigured("Entre no iCloud neste aparelho (Ajustes do Sistema → Apple ID) para sincronizar.")
        }
        let database = container.privateCloudDatabase
        let id = CKRecord.ID(recordName: Self.recordName)
        let existing = try await existingKey(in: database, id: id)
        let key: String
        if let existing { key = existing } else { key = try await createKey(in: database, id: id) }
        Keychain.write(key, service: Self.cacheService)
        return key
    }

    private func existingKey(in database: CKDatabase, id: CKRecord.ID) async throws -> String? {
        do {
            return try await database.record(for: id)[Self.field] as? String
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    private func createKey(in database: CKDatabase, id: CKRecord.ID) async throws -> String {
        let record = CKRecord(recordType: Self.recordType, recordID: id)
        let key = Self.randomKey()
        record[Self.field] = key
        do {
            // `.ifServerRecordUnchanged` on a new record = "create only if absent".
            let (results, _) = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged)
            _ = try results[id]?.get()
            return key
        } catch let error as CKError where error.code == .serverRecordChanged {
            // Another device won the race; use its key.
            guard let winner = try await existingKey(in: database, id: id) else { throw error }
            return winner
        }
    }

    static func hasCloudKitEntitlement(for identifier: String) -> Bool {
        #if os(macOS)
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(task, "com.apple.developer.icloud-container-identifiers" as CFString, nil),
              let containers = value as? [String] else { return false }
        return containers.contains(identifier)
        #else
        return true   // iOS builds are always signed with their entitlements.
        #endif
    }

    static func randomKey() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// Development override: `QUIRE_ACCOUNT_KEY` in the environment (Xcode scheme), so two
/// builds can share an account against a local quire-api before iCloud is provisioned.
public struct FixedAccountKey: AccountKeyProviding {
    public let key: String
    public init(_ key: String) { self.key = key }
    public func accountKey() async throws -> String { key }

    public static func fromEnvironment(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> FixedAccountKey? {
        guard let key = environment["QUIRE_ACCOUNT_KEY"], key.count >= 32 else { return nil }
        return FixedAccountKey(key)
    }
}
