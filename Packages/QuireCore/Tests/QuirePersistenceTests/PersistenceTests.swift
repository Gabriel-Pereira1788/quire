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

    func test_loadFolders_whenNoFoldersFile_returnsEmpty() throws {
        XCTAssertEqual(try makeDocuments().loadFolders(), [])
    }

    func test_saveFolders_thenLoadFolders_roundTripsFolders() throws {
        let sut = try makeDocuments()
        let folder = Folder(id: UUID(), name: "Poemas", created: fixedDate)
        try sut.saveFolders([folder])

        XCTAssertEqual(try sut.loadFolders(), [folder])
    }

    func test_loadIndex_whenDocumentPredatesFolders_decodesFolderIDAsNil() throws {
        let sut = try makeDocuments()
        let json = """
        [{"id":"\(UUID().uuidString)","title":"Draft","created":"2023-11-14T22:13:20Z",
          "modified":"2023-11-14T22:13:20Z","snippet":""}]
        """
        try Data(json.utf8).write(to: sut.directory.appendingPathComponent("index.json"))

        XCTAssertEqual(try sut.loadIndex().first?.folderID, nil)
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
        try conversations.save([makeMessage("hi")], for: id)

        documents.removeDocument(id)

        XCTAssertEqual(documents.readBody(id), "")
        XCTAssertEqual(try conversations.load(for: id), [])
    }

    // MARK: ConversationRepository

    func test_load_whenFileMissing_returnsEmpty() throws {
        XCTAssertEqual(try ConversationRepository(directory: makeDirectory()).load(for: UUID()), [])
    }

    func test_load_whenFileIsCorrupt_throwsCorruptConversation() throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let id = UUID()
        try Data("not json".utf8).write(to: directory.appendingPathComponent("\(id.uuidString).chat.json"))

        XCTAssertThrowsError(try ConversationRepository(directory: directory).load(for: id)) {
            XCTAssertEqual($0 as? StorageError, .corruptConversation)
        }
    }

    func test_load_whenFileIsCorrupt_keepsACopyOfTheOriginal() throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let id = UUID()
        let file = directory.appendingPathComponent("\(id.uuidString).chat.json")
        try Data("not json".utf8).write(to: file)

        _ = try? ConversationRepository(directory: directory).load(for: id)

        let backup = try String(contentsOf: file.appendingPathExtension("corrupt"), encoding: .utf8)
        XCTAssertEqual(backup, "not json")
    }

    func test_save_thenLoad_roundTripsMessagesWithProposal() throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let sut = ConversationRepository(directory: directory)
        let proposal = Proposal(id: UUID(), action: "improve", location: 3, length: 5, original: "old", revised: "new",
                                notes: ["note"], intentRaw: "reorders", status: .pending, isDemo: true)
        let messages = [makeMessage("Hi"), makeMessage("Hello", proposal: proposal)]
        let id = UUID()

        try sut.save(messages, for: id)

        XCTAssertEqual(try sut.load(for: id), messages)
    }

    func test_save_whenDirectoryMissing_throwsUnwritable() {
        let sut = ConversationRepository(directory: makeDirectory())

        XCTAssertThrowsError(try sut.save([makeMessage("Hi")], for: UUID())) {
            guard case .unwritable = $0 as? StorageError else { return XCTFail("unexpected \($0)") }
        }
    }

    func test_conversations_areKeptPerDocument() throws {
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let sut = ConversationRepository(directory: directory)
        let first = UUID(), second = UUID()
        let message = makeMessage("only in a")

        try sut.save([message], for: first)

        XCTAssertEqual(try sut.load(for: first), [message])
        XCTAssertEqual(try sut.load(for: second), [])
    }
}
