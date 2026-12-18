import QuireDomain
import XCTest
@testable import QuireAI

final class FallbackProviderTests: XCTestCase {
    private struct Stub: AIProvider {
        let result: Result<String, AIError>
        var isDemo: Bool { false }
        var displayName: String { "stub" }
        func complete(system: String, messages: [AIMessage]) async throws -> String { try result.get() }
    }

    func test_usesThePrimary_whenItAnswers() async throws {
        let sut = FallbackProvider(primary: Stub(result: .success("do Mac")), fallback: Stub(result: .success("local")))

        let reply = try await sut.complete(system: "", messages: [])

        XCTAssertEqual(reply, "do Mac")
    }

    func test_fallsBack_onlyWhenThePrimaryIsUnreachable() async throws {
        let sut = FallbackProvider(primary: Stub(result: .failure(.unavailable("Mac desligado"))),
                                   fallback: Stub(result: .success("local")))

        let reply = try await sut.complete(system: "", messages: [])

        XCTAssertEqual(reply, "local")
    }

    func test_keepsOtherErrors_fromThePrimary() async {
        let sut = FallbackProvider(primary: Stub(result: .failure(.remote("Limite do plano"))),
                                   fallback: Stub(result: .success("local")))

        do {
            _ = try await sut.complete(system: "", messages: [])
            XCTFail("expected the primary's error")
        } catch AIError.remote(let message) {
            XCTAssertEqual(message, "Limite do plano")
        } catch {
            XCTFail("\(error)")
        }
    }
}
