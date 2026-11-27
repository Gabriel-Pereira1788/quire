import Combine
import QuireAI
import QuireDomain
import XCTest
@testable import QuireAssistant

// Improve requests, proposal status, history sent to the provider, develop and quote.

@MainActor
final class AssistantProposalTests: AssistantTestCase {
    func test_improve_withDemoProvider_attachesPendingProposalAndCallsCompletion() async throws {
        let (sut, _) = makeSUT()
        let completed = expectation(description: "completion")
        var received: Proposal?

        sut.improve(passage: "it  actually works .", range: NSRange(location: 4, length: 20), title: "T", body: "B") {
            received = $0
            completed.fulfill()
        }
        await fulfillment(of: [completed], timeout: 5)

        let proposal = try XCTUnwrap(received)
        XCTAssertEqual(proposal.revised, "It works.")
        XCTAssertEqual(proposal.range, NSRange(location: 4, length: 20))
        XCTAssertEqual(proposal.status, .pending)
        XCTAssertEqual(proposal.intent, .improves)
        XCTAssertEqual(sut.messages.last?.proposal, proposal)
    }

    func test_improve_whenPassageAlreadyClean_repliesWithoutProposal() async {
        let (sut, _) = makeSUT()

        sut.improve(passage: "It works.", range: NSRange(location: 0, length: 9), title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertNil(sut.messages.last?.proposal)
        XCTAssertEqual(sut.messages.last?.text, "This passage already reads clearly — I have no changes to suggest.")
    }

    func test_setStatus_updatesProposalAndPersists() async throws {
        let (sut, store) = makeSUT()
        let completed = expectation(description: "completion")
        var received: Proposal?
        sut.improve(passage: "it  actually works .", range: NSRange(location: 0, length: 20), title: "T", body: "B") {
            received = $0
            completed.fulfill()
        }
        await fulfillment(of: [completed], timeout: 5)
        let id = try XCTUnwrap(received).id

        sut.setStatus(.applied, for: id, revised: "Edited by author")

        let persisted = try XCTUnwrap(store.saved[documentID]?.last?.proposal)
        XCTAssertEqual(persisted.status, .applied)
        XCTAssertEqual(persisted.revised, "Edited by author")
    }

    func test_setStatus_whenProposalUnknown_changesNothing() {
        let (sut, _) = makeSUT()
        sut.draft = "Hello"
        sut.send(title: "T", body: "B")
        let before = sut.messages

        sut.setStatus(.discarded, for: UUID())

        XCTAssertEqual(sut.messages, before)
    }

    // MARK: History sent to the provider

    func test_send_whenSecondQuestion_sendsPriorTurnsThenNewPrompt() async {
        let spy = ProviderSpy()
        let (sut, _) = makeSUT(provider: spy)
        sut.draft = "one"
        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)
        sut.draft = "two"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        let second = spy.requests[1]
        XCTAssertEqual(second.map(\.role), [.user, .assistant, .user])
        XCTAssertEqual(second[0].content, "one")
        XCTAssertEqual(second[1].content, "reply")
        XCTAssertTrue(second[2].content.hasSuffix("\n\ntwo"))
    }

    func test_send_whenFirstQuestion_sendsOnlyThePrompt() async {
        let spy = ProviderSpy()
        let (sut, _) = makeSUT(provider: spy)
        sut.draft = "one"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertEqual(spy.requests.first?.map(\.role), [.user])
    }

    func test_send_whenPriorTurnHasQuote_prefixesQuoteInHistory() async {
        let spy = ProviderSpy()
        let (sut, _) = makeSUT(provider: spy)
        sut.pendingQuote = "a passage"
        sut.draft = "one"
        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)
        sut.draft = "two"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertEqual(spy.requests[1][0].content, "> a passage\n\none")
    }

    // MARK: Develop and quote

    func test_discuss_setsPendingQuote() {
        let sut = makeDemoViewModel()

        sut.discuss(passage: "a passage")

        XCTAssertEqual(sut.pendingQuote, "a passage")
    }

    func test_develop_appendsUserMessageWithQuote() {
        let (sut, _) = makeSUT()

        sut.develop(passage: "an idea", title: "T", body: "B")

        XCTAssertEqual(sut.messages.first?.text, "Help me develop this idea.")
        XCTAssertEqual(sut.messages.first?.quote, "an idea")
        XCTAssertTrue(sut.isWorking)
    }
}
