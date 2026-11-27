import QuireDomain
import XCTest
@testable import QuirePersistence

/// Pins the on-disk behavior: layout, round trips, and the failure modes callers rely on today.
final class PersistenceTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func makeDocuments() throws -> DocumentRepository {
        let sut = DocumentRepository(directory: makeDirectory())
        try sut.prepare()
        return sut
    }

    private func makeMessage(_ text: String, proposal: Proposal? = nil) -> ChatMessage {
        ChatMessage(id: UUID(), role: .user, text: text, proposal: proposal, date: fixedDate)
    }

    // MARK: DocumentRepository

    func test_loadIndex_whenNoIndexFile_returnsEmpty() throws {
        XCTAssertEqual(try makeDocuments().loadIndex(), [])
    }

    func test_saveIndex_thenLoadIndex_roundTripsDocuments() throws {
        let sut = try makeDocuments()
        let doc = DocumentMeta(id: UUID(), title: "Draft", created: fixedDate, modified: fixedDate, snippet: "Hello")
        try sut.saveIndex([doc])

        XCTAssertEqual(try sut.loadIndex(), [doc])
    }

    func test_loadIndex_whenFileIsCorrupt_throws() throws {
        let sut = try makeDocuments()
        try Data("not json".utf8).write(to: sut.directory.appendingPathComponent("index.json"))

        XCTAssertThrowsError(try sut.loadIndex())
    }

    func test_prepare_whenDirectoryMissing_createsIt() throws {
        let sut = DocumentRepository(directory: makeDirectory())

        try sut.prepare()

        XCTAssertTrue(FileManager.default.fileExists(atPath: sut.directory.path))
    }

    func test_readBody_whenFileMissing_returnsEmptyString() throws {
        XCTAssertEqual(try makeDocuments().readBody(UUID()), "")
    }

    func test_writeBody_thenReadBody_roundTripsText() throws {
        let sut = try makeDocuments()
        let id = UUID()
        try sut.writeBody(id, "# Title\n\nBody ✓")

        XCTAssertEqual(sut.readBody(id), "# Title\n\nBody ✓")
    }

    func test_writeBody_usesDocumentIDAsMarkdownFileName() throws {
        let sut = try makeDocuments()
        let id = UUID()

        try sut.writeBody(id, "x")

        XCTAssertTrue(FileManager.default.fileExists(atPath: sut.directory.appendingPathComponent("\(id.uuidString).md").path))
    }

    func test_removeDocument_removesBodyAndConversation() throws {
        let directory = makeDirectory()
        let documents = DocumentRepository(directory: directory)
        let conversations = ConversationRepository(directory: directory)
        try documents.prepare()
        let id = UUID()
        try documents.writeBody(id, "text")
        conversations.save([makeMessage("hi")], for: id)

        documents.removeDocument(id)

        XCTAssertEqual(documents.readBody(id), "")
        XCTAssertEqual(conversations.load(for: id), [])
    }

    // MARK: ConversationRepository

    func test_load_whenFileMissing_returnsEmpty() {
        XCTAssertEqual(ConversationRepository(directory: makeDirectory()).load(for: UUID()), [])
    }

    func test_load_whenFileIsCorrupt_returnsEmptySilently() throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let id = UUID()
        try Data("not json".utf8).write(to: directory.appendingPathComponent("\(id.uuidString).chat.json"))

        XCTAssertEqual(ConversationRepository(directory: directory).load(for: id), [])
    }

    func test_save_thenLoad_roundTripsMessagesWithProposal() throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let sut = ConversationRepository(directory: directory)
        let proposal = Proposal(id: UUID(), action: "improve", location: 3, length: 5, original: "old", revised: "new",
                                notes: ["note"], intentRaw: "reorders", status: .pending, isDemo: true)
        let messages = [makeMessage("Hi"), makeMessage("Hello", proposal: proposal)]
        let id = UUID()

        sut.save(messages, for: id)

        XCTAssertEqual(sut.load(for: id), messages)
    }

    func test_save_whenDirectoryMissing_failsSilently() {
        let directory = makeDirectory()
        let sut = ConversationRepository(directory: directory)
        let id = UUID()

        sut.save([makeMessage("Hi")], for: id)

        XCTAssertEqual(sut.load(for: id), [])
    }

    func test_conversations_areKeptPerDocument() throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let sut = ConversationRepository(directory: directory)
        let a = UUID(), b = UUID()
        let message = makeMessage("only in a")

        sut.save([message], for: a)

        XCTAssertEqual(sut.load(for: a), [message])
        XCTAssertEqual(sut.load(for: b), [])
    }
}
