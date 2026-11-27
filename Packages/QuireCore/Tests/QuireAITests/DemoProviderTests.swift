import QuireDomain
import XCTest
@testable import QuireAI

final class DemoProviderTests: XCTestCase {
    private let sut = DemoProvider(latency: .zero)

    func test_isDemo_isTrue() {
        XCTAssertTrue(sut.isDemo)
    }

    func test_mechanicalCleanup_removesFillerFixesSpacingAndCapitalizes() {
        XCTAssertEqual(DemoProvider.mechanicalCleanup("it  actually works . really"), "It works. Really")
    }

    func test_complete_whenImproving_returnsParsableRevision() async throws {
        let prompt = Prompts.improve(passage: "it  actually works .", title: "T", body: "B")

        let reply = try await sut.complete(system: Prompts.system, messages: [AIMessage(role: .user, content: prompt)])

        XCTAssertEqual(Prompts.parseRevision(reply)?.text, "It works.")
    }

    func test_complete_whenDeveloping_explainsNoModelIsConnected() async throws {
        let prompt = Prompts.develop(passage: "idea", title: "T", body: "B")

        let reply = try await sut.complete(system: Prompts.system, messages: [AIMessage(role: .user, content: prompt)])

        XCTAssertTrue(reply.contains("nenhum modelo de IA está conectado"))
    }

    func test_complete_whenChatting_reportsDocumentWordCount() async throws {
        let prompt = Prompts.chat(question: "Hi", quote: nil, title: "T", body: "one two three")

        let reply = try await sut.complete(system: Prompts.system, messages: [AIMessage(role: .user, content: prompt)])

        XCTAssertTrue(reply.contains("(3 palavras)"))
    }
}
