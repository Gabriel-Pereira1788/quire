import QuireAI
import XCTest
@testable import QuireSettings

@MainActor
final class SettingsViewModelTests: XCTestCase {
    private final class KeyStoreFake: APIKeyStoring {
        var key: String?
        func read() -> String? { key }
        func write(_ key: String) { self.key = key }
        func delete() { key = nil }
    }

    private func makeDefaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
    }

    private func makeSUT(keyStore: KeyStoreFake = KeyStoreFake(), onDevice: Bool = false) throws -> SettingsViewModel {
        let settings = SystemAISettings(defaults: try makeDefaults(), keyStore: keyStore, environment: [:])
        return SettingsViewModel(settings: settings, isOnDeviceAvailable: { onDevice })
    }

    func test_init_loadsCurrentSettings() throws {
        let sut = try makeSUT()

        XCTAssertEqual(sut.engine, .automatic)
        XCTAssertEqual(sut.modelName, AIDefaults.model)
        XCTAssertFalse(sut.hasStoredKey)
    }

    func test_applyEngine_persistsImmediately() throws {
        let defaults = try makeDefaults()
        let settings = SystemAISettings(defaults: defaults, keyStore: KeyStoreFake(), environment: [:])
        let sut = SettingsViewModel(settings: settings)

        sut.applyEngine(.demo)

        XCTAssertEqual(settings.engine, .demo)
        XCTAssertEqual(sut.engine, .demo)
    }

    func test_save_storesKeyModelAndClearsDraft() throws {
        let store = KeyStoreFake()
        let sut = try makeSUT(keyStore: store)
        sut.apiKeyDraft = "sk-1"
        sut.modelName = "vendor/model"

        sut.save()

        XCTAssertEqual(store.key, "sk-1")
        XCTAssertEqual(sut.apiKeyDraft, "")
        XCTAssertTrue(sut.saved)
        XCTAssertTrue(sut.hasStoredKey)
    }

    func test_save_whenModelEmpty_restoresDefaultModel() throws {
        let defaults = try makeDefaults()
        let settings = SystemAISettings(defaults: defaults, keyStore: KeyStoreFake(), environment: [:])
        let sut = SettingsViewModel(settings: settings)
        sut.modelName = ""

        sut.save()

        XCTAssertEqual(settings.model, AIDefaults.model)
    }

    func test_save_whenDraftEmpty_keepsExistingKey() throws {
        let store = KeyStoreFake()
        store.key = "existing"
        let sut = try makeSUT(keyStore: store)

        sut.save()

        XCTAssertEqual(store.key, "existing")
    }

    func test_removeKey_deletesStoredKey() throws {
        let store = KeyStoreFake()
        store.key = "existing"
        let sut = try makeSUT(keyStore: store)

        sut.removeKey()

        XCTAssertNil(store.key)
        XCTAssertFalse(sut.hasStoredKey)
    }

    func test_onDeviceAvailable_reflectsInjectedAvailability() throws {
        XCTAssertTrue(try makeSUT(onDevice: true).onDeviceAvailable)
        XCTAssertFalse(try makeSUT(onDevice: false).onDeviceAvailable)
    }
}
