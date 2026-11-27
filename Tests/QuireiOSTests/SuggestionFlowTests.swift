// Selection actions across library, assistant and editor, with the editor replaced by a spy.

import Combine
import QuireAI
import QuireAssistant
import QuireDocuments
import QuireDomain
import XCTest
@testable import Quire

@MainActor
final class SuggestionFlowTests: XCTestCase {
    private final class EditorSpy: TextEditing {
        var accepts = true
        var replacements: [String] = []

        func replace(original: String, at range: NSRange, with replacement: String) -> Bool {
            replacements.append(replacement)
            return accepts
        }
    }

    private struct Harness {
        let sut: SuggestionFlow
        let assistant: AssistantViewModel
        let editor: EditorSpy
    }

    private func makeHarness() -> Harness {
        let library = DocumentListViewModel(documents: DocumentStoreFake())
        library.create(title: "Essay")
        let assistant = AssistantViewModel(configuration: DemoConfiguration(),
                                           conversations: ConversationStoreFake(),
                                           makeProvider: { DemoProvider(latency: .zero) })
        assistant.bind(to: library.selectedID)
        let sut = SuggestionFlow(library: library, assistant: assistant)
        let editor = EditorSpy()
        sut.editor = editor
        return Harness(sut: sut, assistant: assistant, editor: editor)
    }

    private func waitUntilIdle(_ assistant: AssistantViewModel) async {
        guard assistant.isWorking else { return }
        var cancellable: AnyCancellable?
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            cancellable = assistant.$isWorking.filter { !$0 }.first().sink { _ in continuation.resume() }
        }
        cancellable?.cancel()
    }

    private func firstProposal(of assistant: AssistantViewModel) throws -> Proposal {
        try XCTUnwrap(assistant.messages.compactMap(\.proposal).first)
    }

    func test_perform_whenPassageIsBlank_doesNothing() {
        let harness = makeHarness()
        var assistantRequested = false
        harness.sut.onAssistantNeeded = { assistantRequested = true }

        harness.sut.perform(.improve, passage: "  \n", range: NSRange(location: 0, length: 2))

        XCTAssertFalse(assistantRequested)
        XCTAssertEqual(harness.assistant.messages, [])
    }

    func test_perform_discuss_quotesThePassageAndShowsTheAssistant() {
        let harness = makeHarness()
        var assistantRequested = false
        harness.sut.onAssistantNeeded = { assistantRequested = true }

        harness.sut.perform(.discuss, passage: "a thought", range: NSRange(location: 0, length: 9))

        XCTAssertTrue(assistantRequested)
        XCTAssertEqual(harness.assistant.pendingQuote, "a thought")
    }

    func test_perform_improve_producesAPendingProposal() async throws {
        let harness = makeHarness()

        harness.sut.perform(.improve, passage: "it  actually works .", range: NSRange(location: 0, length: 20))
        await waitUntilIdle(harness.assistant)

        let proposal = try firstProposal(of: harness.assistant)
        XCTAssertEqual(proposal.status, .pending)
        XCTAssertEqual(proposal.revised, "It works.")
    }

    func test_perform_compare_opensReviewWhenTheProposalResolves() async {
        let harness = makeHarness()
        let reviewed = expectation(description: "review")
        harness.sut.onReview = { _ in reviewed.fulfill() }

        harness.sut.perform(.compare, passage: "it  actually works .", range: NSRange(location: 0, length: 20))

        await fulfillment(of: [reviewed], timeout: 5)
    }

    func test_apply_whenEditorAccepts_marksProposalApplied() async throws {
        let harness = makeHarness()
        harness.sut.perform(.improve, passage: "it  actually works .", range: NSRange(location: 0, length: 20))
        await waitUntilIdle(harness.assistant)
        let proposal = try firstProposal(of: harness.assistant)

        let applied = harness.sut.apply(proposal, revised: "Edited")

        XCTAssertTrue(applied)
        XCTAssertEqual(harness.editor.replacements, ["Edited"])
        XCTAssertEqual(try firstProposal(of: harness.assistant).status, .applied)
    }

    func test_apply_whenEditorRejects_reportsFailureAndKeepsProposalPending() async throws {
        let harness = makeHarness()
        harness.editor.accepts = false
        var failed = false
        harness.sut.onApplyFailed = { failed = true }
        harness.sut.perform(.improve, passage: "it  actually works .", range: NSRange(location: 0, length: 20))
        await waitUntilIdle(harness.assistant)
        let proposal = try firstProposal(of: harness.assistant)

        XCTAssertFalse(harness.sut.apply(proposal, revised: "Edited"))

        XCTAssertTrue(failed)
        XCTAssertEqual(try firstProposal(of: harness.assistant).status, .pending)
    }

    func test_discard_marksProposalDiscarded() async throws {
        let harness = makeHarness()
        harness.sut.perform(.improve, passage: "it  actually works .", range: NSRange(location: 0, length: 20))
        await waitUntilIdle(harness.assistant)

        harness.sut.discard(try firstProposal(of: harness.assistant))

        XCTAssertEqual(try firstProposal(of: harness.assistant).status, .discarded)
    }

    func test_sendDraft_appendsTheQuestionToTheConversation() {
        let harness = makeHarness()
        harness.assistant.draft = "What is the thesis?"

        harness.sut.sendDraft()

        XCTAssertEqual(harness.assistant.messages.first?.text, "What is the thesis?")
    }
}
