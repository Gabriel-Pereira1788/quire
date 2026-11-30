// The assistant writes into the document only as a pending proposal the author can accept or discard.

import QuireAI
import QuireDomain
import XCTest
@testable import QuireAssistant

@MainActor
final class AssistantEditTests: AssistantTestCase {
    private struct ScriptedProvider: AIProvider {
        let reply: String
        let isDemo = false
        let displayName = "scripted"

        func complete(system: String, messages: [AIMessage]) async throws -> String { reply }
    }

    private func ask(reply: String, body: String) async throws -> ChatMessage {
        let (sut, _) = makeSUT(provider: ScriptedProvider(reply: reply))
        sut.draft = "escreva"
        sut.send(title: "T", body: body)
        await waitUntilIdle(sut)
        return try XCTUnwrap(sut.messages.last)
    }

    func test_edit_afterFoundText_isAPendingProposalThatKeepsTheAnchor() async throws {
        let reply = "Aqui vai.\n<edit><find>Primeira.</find><replace>Primeira.\n\nNova.</replace></edit>"

        let message = try await ask(reply: reply, body: "Abertura.\n\nPrimeira.\n\nFim.")

        let proposal = try XCTUnwrap(message.proposal)
        XCTAssertEqual([proposal.original, proposal.revised], ["Primeira.", "Primeira.\n\nNova."])
        XCTAssertEqual([proposal.location, proposal.length], [11, 9])
        XCTAssertEqual([proposal.status, proposal.isEdit ? .pending : .applied], [.pending, .pending])
        XCTAssertEqual(proposal.intent, .newIdea)
        XCTAssertEqual(message.text, "Aqui vai.")
    }

    func test_edit_withEmptyFind_appendsAfterTheLastParagraph() async throws {
        let message = try await ask(reply: "<edit><find></find><replace>Um poema.</replace></edit>",
                                    body: "Abertura.\n\nUltima.\n")

        let proposal = try XCTUnwrap(message.proposal)
        XCTAssertEqual([proposal.original, proposal.revised], ["Ultima.", "Ultima.\n\nUm poema."])
        XCTAssertEqual(proposal.location, 11)
    }

    func test_edit_inAnEmptyDocument_insertsAtTheStart() async throws {
        let message = try await ask(reply: "<edit><replace>Um poema.</replace></edit>", body: "")

        let proposal = try XCTUnwrap(message.proposal)
        XCTAssertEqual([proposal.original, proposal.revised], ["", "Um poema."])
        XCTAssertEqual([proposal.location, proposal.length], [0, 0])
    }

    func test_edit_whenFindIsNotInTheDocument_staysPlainChat() async throws {
        let message = try await ask(reply: "<edit><find>Não existe</find><replace>X</replace></edit>", body: "Texto.")

        XCTAssertNil(message.proposal)
    }

    func test_reply_withoutEditBlock_staysPlainChat() async throws {
        let message = try await ask(reply: "Só uma conversa.", body: "Texto.")

        XCTAssertNil(message.proposal)
        XCTAssertEqual(message.text, "Só uma conversa.")
    }
}
