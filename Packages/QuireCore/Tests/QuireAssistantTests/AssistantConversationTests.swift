import Combine
import QuireAI
import QuireDomain
import XCTest
@testable import QuireAssistant

// Binding to a document, persistence of the conversation and sending messages.

@MainActor
final class AssistantConversationTests: AssistantTestCase {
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
        XCTAssertEqual(sut.lastError,
                       "Não foi possível ler esta conversa. Uma cópia do arquivo foi guardada ao lado dele.")
    }

    func test_bind_whenLoadFailsForAnotherReason_reportsGenericError() {
        let store = ConversationStoreFake()
        store.loadError = .unreadable("denied")
        let sut = makeViewModel(store: store)

        sut.bind(to: documentID)

        XCTAssertEqual(sut.lastError, "Não foi possível carregar esta conversa.")
    }

    func test_send_whenSaveFails_keepsMessagesInMemoryAndReportsError() async {
        let store = ConversationStoreFake()
        store.saveError = .unwritable("disk full")
        let (sut, _) = makeSUT(store: store)
        sut.draft = "Hello"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertEqual(sut.messages.map(\.role), [.user, .assistant])
        XCTAssertEqual(sut.lastError, "Não foi possível salvar esta conversa. Por enquanto ela só existe na memória.")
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
}
