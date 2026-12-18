// A Mac host and an iPhone provider talking through a real quire-api.
// Needs the API running (QUIRE_SYNC_TEST_URL, default http://localhost:3999); skipped otherwise.
// Start it with RELAY_HEARTBEAT_SECONDS=1 to also prove the Mac answers the server's pings.

import QuireDomain
import QuirePersistence
@testable import QuireSync
import XCTest
@testable import QuireRelay

@MainActor
final class RelayIntegrationTests: XCTestCase {
    private let baseURL = URL(string: ProcessInfo.processInfo.environment["QUIRE_SYNC_TEST_URL"] ?? "http://localhost:3999/")!
    private var accountKey = ""
    private var services: [String] = []
    private var hosts: [RelayHost] = []

    override func setUp() async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("health"), timeoutInterval: 2)
        request.httpMethod = "GET"
        guard (try? await URLSession.shared.data(for: request)) != nil else {
            throw XCTSkip("quire-api is not running at \(baseURL)")
        }
        accountKey = CloudKitAccountKeyStore.randomKey()
    }

    override func tearDown() async throws {
        hosts.forEach { $0.stop() }
        services.forEach { Keychain.delete(service: $0) }
    }

    private func tokens(_ key: String? = nil) -> SessionTokens {
        let service = "app.quire.relay.test.\(UUID().uuidString)"
        services.append(service)
        return SessionTokens(api: SyncAPIClient(baseURL: baseURL), keys: FixedAccountKey(key ?? accountKey), service: service)
    }

    private func startMac(answer: @escaping RelayHost.Answer) async throws -> RelayHost {
        let host = RelayHost(baseURL: baseURL, tokens: tokens(), keys: FixedAccountKey(accountKey),
                             deviceID: UUID(), name: "Mac do teste", answer: answer)
        hosts.append(host)
        host.start()
        try await waitUntil { host.status == .online }
        return host
    }

    private func iPhone(key: String? = nil) -> RemoteClaudeProvider {
        RemoteClaudeProvider(baseURL: baseURL, tokens: tokens(key), keys: FixedAccountKey(key ?? accountKey))
    }

    private func waitUntil(timeout: Duration = .seconds(5), _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            guard ContinuousClock.now < deadline else { return XCTFail("timed out") }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    func test_theIPhoneGetsTheMacsReply_andUsage() async throws {
        let usage = AIUsage(sessionUsedPercent: 30, model: "claude-opus")
        _ = try await startMac { system, messages in
            ("\(system) | \(messages.last?.content ?? "")", usage)
        }

        let (reply, reported) = try await iPhone().completeReportingUsage(
            system: "Revise", messages: [AIMessage(role: .user, content: "Olá do iPhone")])

        XCTAssertEqual(reply, "Revise | Olá do iPhone")
        XCTAssertEqual(reported, usage)
    }

    func test_aMacError_reachesTheIPhoneAsTheMacsExplanation() async throws {
        _ = try await startMac { _, _ in throw AIError.transport("Limite do plano atingido.") }

        do {
            _ = try await iPhone().complete(system: "", messages: [AIMessage(role: .user, content: "oi")])
            XCTFail("expected an error")
        } catch AIError.remote(let message) {
            XCTAssertEqual(message, "Limite do plano atingido.")
        }
    }

    func test_withoutAMacOnTheAccount_theIPhoneIsToldItIsOffline() async throws {
        _ = try await startMac { _, _ in ("de outra conta", nil) }

        do {
            _ = try await iPhone(key: CloudKitAccountKeyStore.randomKey()).complete(system: "", messages: [])
            XCTFail("expected offline")
        } catch AIError.unavailable(let message) {
            XCTAssertEqual(message, RemoteClaudeProvider.macOffline)
        }
    }

    func test_cancellingOnTheIPhone_cancelsTheWorkOnTheMac() async throws {
        let started = expectation(description: "Mac started")
        let cancelled = expectation(description: "Mac cancelled")
        _ = try await startMac { _, _ in
            started.fulfill()
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                cancelled.fulfill()
                throw error
            }
            return ("tarde demais", nil)
        }

        let ask = Task { try await self.iPhone().complete(system: "", messages: [AIMessage(role: .user, content: "longo")]) }
        await fulfillment(of: [started], timeout: 5)
        ask.cancel()

        await fulfillment(of: [cancelled], timeout: 5)
    }

    func test_theMacStaysConnected_acrossServerPings() async throws {
        let host = try await startMac { _, _ in ("ok", nil) }

        try await Task.sleep(for: .seconds(3.5))

        XCTAssertEqual(host.status, .online)
        let reply = try await iPhone().complete(system: "", messages: [AIMessage(role: .user, content: "ainda aí?")])
        XCTAssertEqual(reply, "ok")
    }
}
