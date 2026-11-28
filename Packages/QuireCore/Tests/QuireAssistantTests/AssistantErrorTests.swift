// When the AI fails, the author is told what happened to their text: nothing.

import QuireAI
import QuireDomain
import XCTest
@testable import QuireAssistant

@MainActor
final class AssistantErrorTests: AssistantTestCase {
    private struct FailingProvider: AIProvider {
        let error: Error
        let isDemo = false
        let displayName = "failing"

        func complete(system: String, messages: [AIMessage]) async throws -> String { throw error }
    }

    private func message(for error: Error) -> String {
        AssistantViewModel.authorMessage(for: error)
    }

    func test_message_alwaysSaysTheTextWasNotChanged() {
        let errors: [Error] = [AIError.notConfigured, AIError.http(500, ""), AIError.badResponse,
                               AIError.transport("x"), URLError(.timedOut)]

        for error in errors {
            XCTAssertTrue(message(for: error).hasSuffix("Nada foi alterado no seu texto."))
        }
    }

    func test_message_explainsTheCause() {
        XCTAssertTrue(message(for: AIError.http(401, "")).hasPrefix("O provedor recusou a chave."))
        XCTAssertTrue(message(for: AIError.http(429, "")).hasPrefix("O provedor pediu para esperar"))
        XCTAssertTrue(message(for: AIError.http(503, "")).contains("(503)"))
        XCTAssertTrue(message(for: AIError.badResponse).hasPrefix("A resposta parou no meio."))
        XCTAssertTrue(message(for: AIError.transport("offline")).hasPrefix("A conexão falhou: offline."))
    }

    func test_message_includesTheProviderReason() {
        XCTAssertTrue(message(for: AIError.http(500, "model overloaded")).contains("model overloaded"))
        XCTAssertTrue(message(for: AIError.http(402, "")).contains("créditos"))
    }

    func test_send_whenProviderFails_surfacesTheFriendlyMessageAndKeepsTheQuestion() async {
        let (sut, _) = makeSUT(provider: FailingProvider(error: AIError.transport("down")))
        sut.draft = "Hello"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertEqual(sut.lastError, "A conexão falhou: down. Nada foi alterado no seu texto.")
        XCTAssertEqual(sut.messages.map(\.role), [.user])
    }
}
