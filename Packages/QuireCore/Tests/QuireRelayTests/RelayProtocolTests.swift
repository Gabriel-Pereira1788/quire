import QuireDomain
import XCTest
@testable import QuireRelay

final class RelayProtocolTests: XCTestCase {
    private let cipher = RelayCipher(accountKey: "conta-a")
    private let id = UUID()

    private func event(_ type: String, _ data: String? = nil) -> StreamEvent {
        try! JSONDecoder().decode(StreamEvent.self, from: JSONSerialization.data(withJSONObject: ["type": type, "data": data as Any].compactMapValues { $0 is NSNull ? nil : $0 }))
    }

    func test_done_returnsTheReplyAndUsage() throws {
        let usage = AIUsage(sessionUsedPercent: 40, model: "claude-opus")
        let sealed = try cipher.seal(RelayReply(requestID: id, text: "Pronto.", usage: usage), as: .reply)

        let settled = try RemoteClaudeProvider.settle(event("done", sealed), id: id, cipher: cipher)

        XCTAssertEqual(settled?.reply, "Pronto.")
        XCTAssertEqual(settled?.usage, usage)
    }

    func test_done_forAnotherRequest_isRefused() throws {
        let sealed = try cipher.seal(RelayReply(requestID: UUID(), text: "De outra pergunta", usage: nil), as: .reply)

        XCTAssertThrowsError(try RemoteClaudeProvider.settle(event("done", sealed), id: id, cipher: cipher)) {
            guard case AIError.badResponse = $0 else { return XCTFail("\($0)") }
        }
    }

    func test_failed_carriesTheMacsExplanation() throws {
        let sealed = try cipher.seal(RelayFailure(message: "Limite do plano atingido."), as: .failure)

        XCTAssertThrowsError(try RemoteClaudeProvider.settle(event("failed", sealed), id: id, cipher: cipher)) {
            guard case AIError.remote(let message) = $0 else { return XCTFail("\($0)") }
            XCTAssertEqual(message, "Limite do plano atingido.")
        }
    }

    func test_hostGone_isUnavailable_soAnotherProviderMayAnswer() {
        XCTAssertThrowsError(try RemoteClaudeProvider.settle(event("host_gone"), id: id, cipher: cipher)) {
            guard case AIError.unavailable = $0 else { return XCTFail("\($0)") }
        }
    }

    func test_timeout_isATransportError() {
        XCTAssertThrowsError(try RemoteClaudeProvider.settle(event("timeout"), id: id, cipher: cipher)) {
            guard case AIError.transport = $0 else { return XCTFail("\($0)") }
        }
    }

    func test_chunk_keepsReading() throws {
        XCTAssertNil(try RemoteClaudeProvider.settle(event("chunk", "YQ=="), id: id, cipher: cipher))
    }

    func test_connectURL_usesWebSocketSchemes() throws {
        let device = UUID()
        let local = try XCTUnwrap(RelayEndpoints.connect(base: URL(string: "http://localhost:3000/")!, deviceID: device, name: "Mac de Ana"))
        let remote = try XCTUnwrap(RelayEndpoints.connect(base: URL(string: "https://api.quire.app/")!, deviceID: device, name: "Mac"))

        XCTAssertEqual(local.absoluteString,
                       "ws://localhost:3000/v1/hosts/connect?deviceId=\(device.uuidString.lowercased())&name=Mac%20de%20Ana")
        XCTAssertEqual(remote.scheme, "wss")
    }

    func test_recentIDs_refuseARepeat_andForgetTheOldest() {
        var ids = RecentIDs(limit: 2)
        let (a, b, c) = (UUID(), UUID(), UUID())

        XCTAssertTrue(ids.insert(a))
        XCTAssertFalse(ids.insert(a))
        XCTAssertTrue(ids.insert(b))
        XCTAssertTrue(ids.insert(c))
        XCTAssertTrue(ids.insert(a), "a fell out of the window")
    }

    func test_backoff_doublesUpToAMinute() {
        XCTAssertEqual(RelayHost.backoff(after: 1), 2)
        XCTAssertEqual(RelayHost.backoff(after: 3), 8)
        XCTAssertEqual(RelayHost.backoff(after: 20), 60)
    }
}
