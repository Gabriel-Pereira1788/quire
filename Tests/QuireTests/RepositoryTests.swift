import QuireDomain
import XCTest
@testable import Quire

/// Characterization tests: pin the current persistence behavior before it moves to a package.
final class RepositoryTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func makeDocumentRepository() throws -> DocumentRepository {
        let sut = DocumentRepository(directory: makeDirectory())
        try sut.prepare()
        return sut
    }

    // MARK: DocumentRepository

    func test_loadIndex_whenNoIndexFile_returnsEmpty() throws {
        let sut = try makeDocumentRepository()

        XCTAssertEqual(try sut.loadIndex(), [])
    }

    func test_saveIndex_thenLoadIndex_roundTripsDocuments() throws {
        let sut = try makeDocumentRepository()
        let doc = DocumentMeta(id: UUID(), title: "Draft", created: fixedDate, modified: fixedDate, snippet: "Hello")
        try sut.saveIndex([doc])

        let loaded = try sut.loadIndex()

        XCTAssertEqual(loaded, [doc])
    }

    func test_loadIndex_whenFileIsCorrupt_throws() throws {
        let sut = try makeDocumentRepository()
        try Data("not json".utf8).write(to: sut.directory.appendingPathComponent("index.json"))

        XCTAssertThrowsError(try sut.loadIndex())
    }

    func test_readBody_whenFileMissing_returnsEmptyString() throws {
        let sut = try makeDocumentRepository()

        XCTAssertEqual(sut.readBody(UUID()), "")
    }

    func test_writeBody_thenReadBody_roundTripsText() throws {
        let sut = try makeDocumentRepository()
        let id = UUID()
        try sut.writeBody(id, "# Title\n\nBody ✓")

        XCTAssertEqual(sut.readBody(id), "# Title\n\nBody ✓")
    }

    func test_fileURLs_useDocumentIDInsideDirectory() throws {
        let sut = try makeDocumentRepository()
        let id = UUID()

        XCTAssertEqual(sut.fileURL(id), sut.directory.appendingPathComponent("\(id.uuidString).md"))
        XCTAssertEqual(sut.conversationURL(id), sut.directory.appendingPathComponent("\(id.uuidString).chat.json"))
    }

    // MARK: ConversationRepository

    func test_load_whenFileMissing_returnsEmpty() {
        let sut = ConversationRepository()
        let url = makeDirectory().appendingPathComponent("missing.chat.json")

        XCTAssertEqual(sut.load(from: url), [])
    }

    func test_load_whenFileIsCorrupt_returnsEmptySilently() throws {
        let sut = ConversationRepository()
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("bad.chat.json")
        try Data("not json".utf8).write(to: url)

        XCTAssertEqual(sut.load(from: url), [])
    }

    func test_save_thenLoad_roundTripsMessagesWithProposal() throws {
        let sut = ConversationRepository()
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("a.chat.json")
        let proposal = Proposal(id: UUID(), action: "improve", location: 3, length: 5, original: "old", revised: "new",
                                notes: ["note"], intentRaw: "reorders", status: .pending, isDemo: true)
        let messages = [
            ChatMessage(id: UUID(), role: .user, text: "Hi", quote: "q", date: fixedDate),
            ChatMessage(id: UUID(), role: .assistant, text: "Hello", proposal: proposal, isDemo: true, date: fixedDate)
        ]
        sut.save(messages, to: url)

        XCTAssertEqual(sut.load(from: url), messages)
    }

    func test_save_whenDirectoryMissing_failsSilently() {
        let sut = ConversationRepository()
        let url = makeDirectory().appendingPathComponent("a.chat.json")

        sut.save([ChatMessage(id: UUID(), role: .user, text: "Hi", date: fixedDate)], to: url)

        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
}
