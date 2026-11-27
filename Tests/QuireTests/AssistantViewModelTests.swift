import Combine
import QuireAI
import QuireDomain
import QuirePersistence
import XCTest
@testable import Quire

/// Characterization tests. Configuration and provider are injected, so nothing here
/// touches `UserDefaults`, the Keychain or the network.
@MainActor
final class AssistantViewModelTests: XCTestCase {
    private struct Configuration: AIConfiguration {
        var engine: AIEngine = .demo
        var model = "test/model"
        var apiKey: String?
    }

    /// Records what it was asked and answers with a fixed reply.
    private final class ProviderSpy: AIProvider, @unchecked Sendable {
        // Safe: every access to `requests` goes through `lock`.
        private let lock = NSLock()
        private var recorded: [[AIMessage]] = []
        let isDemo = false
        let displayName = "spy"

        var requests: [[AIMessage]] { lock.withLock { recorded } }

        func complete(system: String, messages: [AIMessage]) async throws -> String {
            lock.withLock { recorded.append(messages) }
            return "reply"
        }
    }

    /// In-memory conversations: view model tests never touch disk.
    private final class ConversationStoreFake: ConversationStoring {
        var saved: [UUID: [ChatMessage]] = [:]
        var loadError: StorageError?
        var saveError: StorageError?

        func load(for documentID: UUID) throws -> [ChatMessage] {
            if let loadError { throw loadError }
            return saved[documentID] ?? []
        }

        func save(_ messages: [ChatMessage], for documentID: UUID) throws {
            if let saveError { throw saveError }
            saved[documentID] = messages
        }
    }

    private let documentID = UUID()

    private func makeProviderSUT(configuration: Configuration = Configuration()) -> AssistantViewModel {
        AssistantViewModel(configuration: configuration,
                           makeProvider: { AIAdapterFactory(configuration: configuration).make() })
    }

    private func makeSUT(provider: AIProvider? = nil,
                         store: ConversationStoreFake = ConversationStoreFake()) -> (sut: AssistantViewModel, store: ConversationStoreFake) {
        let sut = makeViewModel(provider: provider, store: store)
        sut.bind(to: documentID)
        return (sut, store)
    }

    private func makeViewModel(provider: AIProvider? = nil, store: ConversationStoreFake) -> AssistantViewModel {
        let make: () -> AIProvider = { provider ?? DemoProvider(latency: .zero) }
        return AssistantViewModel(configuration: Configuration(), conversations: store, makeProvider: make)
    }

    private func waitUntilIdle(_ sut: AssistantViewModel) async {
        guard sut.isWorking else { return }
        var cancellable: AnyCancellable?
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            cancellable = sut.$isWorking.filter { !$0 }.first().sink { _ in continuation.resume() }
        }
        cancellable?.cancel()
    }

    private func makeDemoViewModel() -> AssistantViewModel {
        makeViewModel(store: ConversationStoreFake())
    }

    // MARK: Provider

    func test_isDemo_whenEngineIsDemo_isTrueWithReason() {
        let sut = makeProviderSUT()

        XCTAssertTrue(sut.isDemo)
        XCTAssertEqual(sut.demoReason, "Demo mode is selected in Settings (⌘,).")
    }

    func test_demoReason_whenOnlineWithoutKey_blamesMissingKey() {
        let sut = makeProviderSUT(configuration: Configuration(engine: .online))

        XCTAssertEqual(sut.demoReason, "No OpenRouter API key is configured. Add one in Settings (⌘,).")
    }

    func test_demoReason_whenUsingRealProvider_isNil() {
        let sut = AssistantViewModel(makeProvider: { ProviderSpy() })

        XCTAssertNil(sut.demoReason)
    }

    func test_reloadProvider_whenFactoryChanges_swapsProvider() {
        var useSpy = false
        let spy = ProviderSpy()
        let sut = AssistantViewModel(makeProvider: { useSpy ? (spy as AIProvider) : DemoProvider(latency: .zero) })
        XCTAssertTrue(sut.isDemo)

        useSpy = true
        sut.reloadProvider()

        XCTAssertFalse(sut.isDemo)
    }

    // MARK: Binding and persistence

    func test_bind_whenConversationWasSaved_loadsMessages() throws {
        let (first, store) = makeSUT()
        first.draft = "Hello"
        first.send(title: "T", body: "B")
        first.cancel()
        let saved = first.messages

        let sut = makeViewModel(store: store)
        sut.bind(to: documentID)

        XCTAssertEqual(sut.messages.map(\.id), saved.map(\.id))
        XCTAssertEqual(sut.messages.first?.text, "Hello")
    }

    func test_bind_whenConversationIsCorrupt_startsEmptyAndExplainsWhy() {
        let store = ConversationStoreFake()
        store.loadError = .corruptConversation
        let sut = makeViewModel(store: store)

        sut.bind(to: documentID)

        XCTAssertEqual(sut.messages, [])
        XCTAssertEqual(sut.lastError, "This conversation couldn’t be read. A copy of the file was kept next to it.")
    }

    func test_bind_whenLoadFailsForAnotherReason_reportsGenericError() {
        let store = ConversationStoreFake()
        store.loadError = .unreadable("denied")
        let sut = makeViewModel(store: store)

        sut.bind(to: documentID)

        XCTAssertEqual(sut.lastError, "This conversation couldn’t be loaded.")
    }

    func test_send_whenSaveFails_keepsMessagesInMemoryAndReportsError() async {
        let store = ConversationStoreFake()
        store.saveError = .unwritable("disk full")
        let (sut, _) = makeSUT(store: store)
        sut.draft = "Hello"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertEqual(sut.messages.map(\.role), [.user, .assistant])
        XCTAssertEqual(sut.lastError, "This conversation couldn’t be saved. It is only kept in memory for now.")
    }

    func test_bind_whenDocumentChanges_resetsTransientState() {
        let (sut, _) = makeSUT()
        sut.draft = "typing"
        sut.pendingQuote = "quote"

        sut.bind(to: nil)

        XCTAssertEqual(sut.draft, "")
        XCTAssertNil(sut.pendingQuote)
        XCTAssertEqual(sut.messages, [])
    }

    func test_bind_whenSameDocument_keepsState() {
        let id = UUID()
        let sut = makeDemoViewModel()
        sut.bind(to: id)
        sut.draft = "typing"

        sut.bind(to: id)

        XCTAssertEqual(sut.draft, "typing")
    }

    func test_clear_removesMessagesAndPersistsEmptyList() {
        let (sut, store) = makeSUT()
        sut.draft = "Hello"
        sut.send(title: "T", body: "B")

        sut.clear()

        XCTAssertEqual(sut.messages, [])
        XCTAssertEqual(store.saved[documentID], [])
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
