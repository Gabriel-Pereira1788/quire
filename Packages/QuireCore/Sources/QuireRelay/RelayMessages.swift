import Foundation
import QuireDomain

// What travels sealed between the iPhone and the Mac. The server sees only base64.

/// `id` and `sentAt` let the Mac refuse a request the server replays.
struct RelayRequest: Codable, Equatable, Sendable {
    var id: UUID
    var sentAt: Date
    var system: String
    var messages: [AIMessage]
}

/// `requestID` echoes the request's own id, so the server can't hand the iPhone the reply
/// to a different question.
struct RelayReply: Codable, Equatable, Sendable {
    var requestID: UUID
    var text: String
    var usage: AIUsage?
}

struct RelayFailure: Codable, Equatable, Sendable {
    var message: String
}

// The plain JSON around the sealed data, as quire-api speaks it.

/// Server → Mac: `request` carries `data`; `cancel` doesn't.
struct HostCommand: Decodable, Sendable {
    let type: String
    let requestId: String
    let data: String?
}

/// Mac → server: `chunk`/`done`/`failed` answer `requestId`; `usage` has none.
struct HostMessage: Encodable, Sendable {
    let type: String
    let requestId: String?
    let data: String
}

/// One `data:` line of the iPhone's event stream.
struct StreamEvent: Decodable, Sendable {
    let type: String
    let data: String?
}

enum RelayEndpoints {
    /// The Mac's WebSocket: `ws` for a local http server, `wss` behind https.
    static func connect(base: URL, deviceID: UUID, name: String) -> URL? {
        guard var components = URLComponents(url: base.appendingPathComponent("v1/hosts/connect"),
                                             resolvingAgainstBaseURL: true) else { return nil }
        components.scheme = components.scheme == "https" ? "wss" : "ws"
        components.queryItems = [URLQueryItem(name: "deviceId", value: deviceID.uuidString.lowercased()),
                                 URLQueryItem(name: "name", value: name)]
        return components.url
    }

    static func requests(base: URL) -> URL {
        base.appendingPathComponent("v1/assistant/requests")
    }
}
