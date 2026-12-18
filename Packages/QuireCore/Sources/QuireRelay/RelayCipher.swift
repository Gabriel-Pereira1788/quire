import CryptoKit
import Foundation

/// AES-GCM under a key only the person's own devices can derive: HKDF-SHA256 of the iCloud
/// account key. quire-api keeps just SHA-256 of that key, so it can route these messages
/// but not read them — neither the text sent to Claude nor the reply.
public struct RelayCipher: Sendable {
    /// Bound into every seal as authenticated data, so one kind of message can't be passed
    /// off as another (a reply replayed as a request, say).
    public enum Purpose: String, Sendable {
        case request, reply, failure, usage
    }

    public enum Failure: Error, Equatable {
        case notBase64
        case sealFailed
    }

    private let key: SymmetricKey

    public init(accountKey: String) {
        key = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data(accountKey.utf8)),
                                     salt: Data("quire.relay.v1".utf8),
                                     info: Data("assistant".utf8),
                                     outputByteCount: 32)
    }

    public func seal<Value: Encodable>(_ value: Value, as purpose: Purpose) throws -> String {
        let box = try AES.GCM.seal(try JSONEncoder().encode(value), using: key, authenticating: Data(purpose.rawValue.utf8))
        guard let combined = box.combined else { throw Failure.sealFailed }
        return combined.base64EncodedString()
    }

    public func open<Value: Decodable>(_ type: Value.Type, from text: String, as purpose: Purpose) throws -> Value {
        guard let data = Data(base64Encoded: text) else { throw Failure.notBase64 }
        let plain = try AES.GCM.open(try AES.GCM.SealedBox(combined: data), using: key,
                                     authenticating: Data(purpose.rawValue.utf8))
        return try JSONDecoder().decode(type, from: plain)
    }
}
