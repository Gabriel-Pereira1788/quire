import XCTest
@testable import QuireSync

final class SyncModelTests: XCTestCase {
    func test_decodesTheAPIDocumentShape() throws {
        let json = #"""
        {"id":"0b9f7a2e-3a8e-4a54-9d5a-1d3c2b1a0f9e","title":"T","body":"B","folderId":null,
         "createdAt":"2026-12-11T10:00:00.000Z","updatedAt":"2026-12-11T10:00:01.000Z",
         "version":2,"deletedAt":null,"seq":7}
        """#
        let doc = try SyncDates.decoder().decode(RemoteDocument.self, from: Data(json.utf8))

        XCTAssertEqual(doc.version, 2)
        XCTAssertNil(doc.folderId)
        XCTAssertEqual(doc.updatedAt.timeIntervalSince(doc.createdAt), 1)
    }

    func test_encodesRootFolderAsExplicitNull() throws {
        let body = SaveDocument(title: "T", body: "B", folderId: nil, createdAt: Date(timeIntervalSince1970: 0),
                                updatedAt: Date(timeIntervalSince1970: 0), baseVersion: 0)
        let text = String(decoding: try SyncDates.encoder().encode(body), as: UTF8.self)

        XCTAssertTrue(text.contains(#""folderId":null"#))
        XCTAssertTrue(text.contains(#""createdAt":"1970-01-01T00:00:00.000Z""#))
    }

    func test_randomKey_isLongEnoughAndURLSafe() {
        let key = CloudKitAccountKeyStore.randomKey()
        XCTAssertGreaterThanOrEqual(key.count, 43)
        XCTAssertNil(key.rangeOfCharacter(from: CharacterSet(charactersIn: "+/=")))
    }

    func test_fixedKey_fromEnvironmentNeedsALongKey() {
        XCTAssertNil(FixedAccountKey.fromEnvironment(["QUIRE_ACCOUNT_KEY": "short"]))
        XCTAssertNotNil(FixedAccountKey.fromEnvironment(["QUIRE_ACCOUNT_KEY": String(repeating: "k", count: 40)]))
    }
}

final class LibraryBackupTests: XCTestCase {
    func test_make_copiesTheWholeLibraryBesideIt() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let documents = root.appendingPathComponent("Documents")
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try "texto".write(to: documents.appendingPathComponent("a.md"), atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: root) }

        let backup = try LibraryBackup.make(of: documents)

        XCTAssertEqual(backup.deletingLastPathComponent().lastPathComponent, "Backups")
        XCTAssertEqual(try String(contentsOf: backup.appendingPathComponent("a.md"), encoding: .utf8), "texto")
        XCTAssertTrue(FileManager.default.fileExists(atPath: documents.appendingPathComponent("a.md").path))
    }

    func test_bundledServerURL_prefersEnvironmentThenInfoPlistThenLocalhost() {
        let empty = Bundle(for: SyncModelTests.self)
        XCTAssertEqual(SyncController.bundledServerURL(bundle: empty, environment: ["QUIRE_SYNC_URL": "https://dev.example.com"]),
                       "https://dev.example.com")
        XCTAssertEqual(SyncController.bundledServerURL(bundle: empty, environment: ["QUIRE_SYNC_URL": "nonsense"]),
                       SyncController.defaultServerURL)
        XCTAssertEqual(SyncController.bundledServerURL(bundle: empty, environment: [:]), SyncController.defaultServerURL)
        // An unexpanded build setting must not be taken for an address.
        XCTAssertNil(SyncController.normalizedURL("$(QUIRE_SYNC_SERVER_URL)"))
    }

    func test_normalizedURL_acceptsHostsAndRejectsJunk() {
        XCTAssertEqual(SyncController.normalizedURL("http://192.168.0.10:3000")?.absoluteString, "http://192.168.0.10:3000/")
        XCTAssertNil(SyncController.normalizedURL("ftp://x"))
        XCTAssertNil(SyncController.normalizedURL(""))
    }
}
