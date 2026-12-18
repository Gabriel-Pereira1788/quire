// Two "devices" — two libraries in temp folders — syncing through a real quire-api.
// Needs the API running (QUIRE_SYNC_TEST_URL, default http://localhost:3999); skipped otherwise.

import QuireDocuments
import QuireDomain
import QuirePersistence
import XCTest
@testable import QuireSync

@MainActor
final class SyncIntegrationTests: XCTestCase {
    private let baseURL = URL(string: ProcessInfo.processInfo.environment["QUIRE_SYNC_TEST_URL"] ?? "http://localhost:3999/")!
    private var accountKey = ""
    private var directories: [URL] = []
    private var tokenServices: [String] = []

    override func setUp() async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent("health"), timeoutInterval: 2)
        request.httpMethod = "GET"
        guard (try? await URLSession.shared.data(for: request)) != nil else {
            throw XCTSkip("quire-api is not running at \(baseURL)")
        }
        accountKey = CloudKitAccountKeyStore.randomKey()
    }

    override func tearDown() async throws {
        directories.forEach { try? FileManager.default.removeItem(at: $0) }
        tokenServices.forEach { Keychain.delete(service: $0) }
    }

    private struct Device {
        let library: DocumentListViewModel
        let engine: SyncEngine
        let backups: () -> Int
    }

    private func makeDevice(_ name: String) -> Device {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        directories.append(directory)
        let library = DocumentListViewModel(documents: DocumentRepository(directory: directory), debounce: .milliseconds(1))
        let service = "app.quire.sync.test.\(UUID().uuidString)"
        tokenServices.append(service)
        var count = 0
        let engine = SyncEngine(library: library, api: SyncAPIClient(baseURL: baseURL), keys: FixedAccountKey(accountKey),
                                stateStore: FileSyncStateStore(directory: directory), deviceName: name,
                                tokenService: service, backup: { count += 1 })
        return Device(library: library, engine: engine, backups: { count })
    }

    private func write(_ device: Device, title: String, body: String, folder: UUID? = nil) -> UUID {
        let doc = device.library.create(title: title)
        device.library.updateBody(doc.id, body)
        if let folder { device.library.move(doc.id, to: folder) }
        device.library.flush()
        return doc.id
    }

    private func assertSynced(_ engine: SyncEngine, file: StaticString = #filePath, line: UInt = #line) {
        if case .failed(let message) = engine.status { XCTFail("sync failed: \(message)", file: file, line: line) }
    }

    func test_documentAndFolderMadeOnMac_appearOnIPhone() async {
        let (mac, phone) = (makeDevice("Mac"), makeDevice("iPhone"))
        let folder = mac.library.createFolder(name: "Ensaios")
        let id = write(mac, title: "Carta", body: "Querida Ana,", folder: folder.id)

        await mac.engine.syncNow()
        await phone.engine.syncNow()

        assertSynced(mac.engine); assertSynced(phone.engine)
        XCTAssertEqual(phone.library.folders.map(\.name), ["Ensaios"])
        let doc = phone.library.documents.first { $0.id == id }
        XCTAssertEqual(doc?.title, "Carta")
        XCTAssertEqual(doc?.folderID, folder.id)
        XCTAssertEqual(phone.library.body(for: id), "Querida Ana,")
        XCTAssertEqual(mac.backups(), 1)
    }

    func test_editOnIPhone_reachesMac() async {
        let (mac, phone) = (makeDevice("Mac"), makeDevice("iPhone"))
        let id = write(mac, title: "Notas", body: "v1")
        await mac.engine.syncNow()
        await phone.engine.syncNow()

        phone.library.updateBody(id, "v2 do iPhone")
        phone.library.flush()
        await phone.engine.syncNow()
        await mac.engine.syncNow()

        XCTAssertEqual(mac.library.body(for: id), "v2 do iPhone")
        XCTAssertEqual(mac.library.documents.count, 1, "an ordinary edit must not create copies")
    }

    func test_firstSync_mergesBothLibraries_withoutReplacingAnything() async {
        let (mac, phone) = (makeDevice("Mac"), makeDevice("iPhone"))
        let fromMac = write(mac, title: "Do Mac", body: "a")
        let fromPhone = write(phone, title: "Do iPhone", body: "b")

        await mac.engine.syncNow()
        await phone.engine.syncNow()
        await mac.engine.syncNow()

        assertSynced(mac.engine); assertSynced(phone.engine)
        for device in [mac, phone] {
            XCTAssertEqual(Set(device.library.documents.map(\.id)), [fromMac, fromPhone])
        }
        XCTAssertEqual(mac.library.body(for: fromPhone), "b")
        XCTAssertEqual(phone.library.body(for: fromMac), "a")
    }

    func test_bothEditTheSameDocument_bothVersionsSurvive() async {
        let (mac, phone) = (makeDevice("Mac"), makeDevice("iPhone"))
        let id = write(mac, title: "Rascunho", body: "original")
        await mac.engine.syncNow()
        await phone.engine.syncNow()

        mac.library.updateBody(id, "versão do Mac")
        mac.library.flush()
        phone.library.updateBody(id, "versão do iPhone")
        phone.library.flush()
        await mac.engine.syncNow()
        await phone.engine.syncNow()   // conflict here: iPhone keeps its text as a copy
        await mac.engine.syncNow()

        for device in [mac, phone] {
            let bodies = Set(device.library.documents.map { device.library.body(for: $0.id) })
            XCTAssertEqual(bodies, ["versão do Mac", "versão do iPhone"], "no text may be lost")
        }
        XCTAssertTrue(phone.library.documents.contains { $0.title == "Rascunho (cópia deste iPhone)" })
    }

    func test_folderRename_reachesTheOtherDevice() async {
        let (mac, phone) = (makeDevice("Mac"), makeDevice("iPhone"))
        let folder = mac.library.createFolder(name: "Poemas")
        await mac.engine.syncNow()
        await phone.engine.syncNow()

        phone.library.renameFolder(folder.id, to: "Poesia")
        await phone.engine.syncNow()
        await mac.engine.syncNow()

        XCTAssertEqual(mac.library.folders.first?.name, "Poesia")
    }

    func test_deleteOnOneDevice_doesNotDeleteOnTheOther() async {
        let (mac, phone) = (makeDevice("Mac"), makeDevice("iPhone"))
        let id = write(mac, title: "Fica", body: "texto")
        await mac.engine.syncNow()
        await phone.engine.syncNow()

        phone.library.delete(id)
        await phone.engine.syncNow()
        await mac.engine.syncNow()

        XCTAssertEqual(mac.library.body(for: id), "texto")
    }
}
