import Combine
import QuireDomain
import XCTest
@testable import Quire

/// Characterization tests. The view model builds its provider from global settings today,
/// so these force `.demo` (deterministic, offline) and restore the stored engine afterwards.
@MainActor
final class AssistantViewModelTests: XCTestCase {
    private var savedEngine: String?
    private let engineKey = "ai.engine"

    override func setUp() async throws {
        try await super.setUp()
        savedEngine = UserDefaults.standard.string(forKey: engineKey)
        AISettings.engine = .demo
    }

    override func tearDown() async throws {
        if let savedEngine {
            UserDefaults.standard.set(savedEngine, forKey: engineKey)
        } else {
            UserDefaults.standard.removeObject(forKey: engineKey)
        }
        try await super.tearDown()
    }

    private func makeSUT() -> (sut: AssistantViewModel, url: URL) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("doc.chat.json")
        let sut = AssistantViewModel()
        sut.bind(to: UUID(), url: url)
        return (sut, url)
    }

    private func waitUntilIdle(_ sut: AssistantViewModel) async {
        guard sut.isWorking else { return }
        var cancellable: AnyCancellable?
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            cancellable = sut.$isWorking.filter { !$0 }.first().sink { _ in continuation.resume() }
        }
        cancellable?.cancel()
    }

    // MARK: Provider

    func test_isDemo_whenEngineIsDemo_isTrueWithReason() {
        let sut = AssistantViewModel()

        XCTAssertTrue(sut.isDemo)
        XCTAssertEqual(sut.demoReason, "Demo mode is selected in Settings (⌘,).")
    }

    func test_demoReason_whenOnlineWithoutKey_blamesMissingKey() throws {
        try XCTSkipIf(AISettings.apiKey != nil, "A real OpenRouter key is configured on this machine")
        AISettings.engine = .online
        let sut = AssistantViewModel()

        XCTAssertEqual(sut.demoReason, "No OpenRouter API key is configured. Add one in Settings (⌘,).")
    }

    // MARK: Binding and persistence

    func test_bind_whenConversationFileExists_loadsMessages() throws {
        let (first, url) = makeSUT()
        first.draft = "Hello"
        first.send(title: "T", body: "B")
        first.cancel()
        let saved = first.messages

        let sut = AssistantViewModel()
        sut.bind(to: UUID(), url: url)

        // Dates are compared out: ISO-8601 persistence drops sub-second precision.
        XCTAssertEqual(sut.messages.map(\.id), saved.map(\.id))
        XCTAssertEqual(sut.messages.first?.text, "Hello")
    }

    func test_bind_whenDocumentChanges_resetsTransientState() {
        let (sut, _) = makeSUT()
        sut.draft = "typing"
        sut.pendingQuote = "quote"

        sut.bind(to: UUID(), url: nil)

        XCTAssertEqual(sut.draft, "")
        XCTAssertNil(sut.pendingQuote)
        XCTAssertEqual(sut.messages, [])
    }

    func test_bind_whenSameDocument_keepsState() {
        let id = UUID()
        let sut = AssistantViewModel()
        sut.bind(to: id, url: nil)
        sut.draft = "typing"

        sut.bind(to: id, url: nil)

        XCTAssertEqual(sut.draft, "typing")
    }

    func test_clear_removesMessagesAndPersistsEmptyList() {
        let (sut, url) = makeSUT()
        sut.draft = "Hello"
        sut.send(title: "T", body: "B")

        sut.clear()

        XCTAssertEqual(sut.messages, [])
        XCTAssertEqual(ConversationRepository().load(from: url), [])
        XCTAssertFalse(sut.isWorking)
    }

    // MARK: Sending

    func test_send_whenDraftIsBlank_doesNothing() {
        let (sut, _) = makeSUT()
        sut.draft = "   \n "

        sut.send(title: "T", body: "B")

        XCTAssertEqual(sut.messages, [])
        XCTAssertFalse(sut.isWorking)
    }

    func test_send_appendsTrimmedUserMessageAndClearsDraftAndQuote() {
        let (sut, _) = makeSUT()
        sut.draft = "  What is this?  "
        sut.pendingQuote = "a passage"

        sut.send(title: "T", body: "B")

        XCTAssertEqual(sut.messages.first?.text, "What is this?")
        XCTAssertEqual(sut.messages.first?.quote, "a passage")
        XCTAssertEqual(sut.draft, "")
        XCTAssertNil(sut.pendingQuote)
        XCTAssertTrue(sut.isWorking)
    }

    func test_send_whenAlreadyWorking_ignoresSecondRequest() {
        let (sut, _) = makeSUT()
        sut.draft = "one"
        sut.send(title: "T", body: "B")
        sut.draft = "two"

        sut.send(title: "T", body: "B")

        XCTAssertEqual(sut.messages.count, 1)
        XCTAssertEqual(sut.draft, "two")
    }

    func test_send_withDemoProvider_appendsDemoAssistantReply() async {
        let (sut, _) = makeSUT()
        sut.draft = "Hello"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertEqual(sut.messages.map(\.role), [.user, .assistant])
        XCTAssertEqual(sut.messages.last?.isDemo, true)
        XCTAssertNil(sut.lastError)
    }

    func test_cancel_whileWorking_stopsWithoutReplyOrError() async {
        let (sut, _) = makeSUT()
        sut.draft = "Hello"
        sut.send(title: "T", body: "B")

        sut.cancel()
        await waitUntilIdle(sut)

        XCTAssertEqual(sut.messages.count, 1)
        XCTAssertNil(sut.lastError)
    }

    // MARK: Improve and proposals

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
        let (sut, url) = makeSUT()
        let completed = expectation(description: "completion")
        var received: Proposal?
        sut.improve(passage: "it  actually works .", range: NSRange(location: 0, length: 20), title: "T", body: "B") {
            received = $0
            completed.fulfill()
        }
        await fulfillment(of: [completed], timeout: 5)
        let id = try XCTUnwrap(received).id

        sut.setStatus(.applied, for: id, revised: "Edited by author")

        let persisted = try XCTUnwrap(ConversationRepository().load(from: url).last?.proposal)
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

    // MARK: Develop and quote

    func test_discuss_setsPendingQuote() {
        let sut = AssistantViewModel()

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
