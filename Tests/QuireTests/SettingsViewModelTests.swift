import QuireAI
import XCTest
@testable import Quire

@MainActor
final class SettingsViewModelTests: XCTestCase {
    private final class KeyStoreFake: APIKeyStoring {
        var key: String?
        func read() -> String? { key }
        func write(_ key: String) { self.key = key }
        func delete() { key = nil }
    }

    private func makeSUT(keyStore: KeyStoreFake = KeyStoreFake(), onDevice: Bool = false) -> SettingsViewModel {
        let settings = SystemAISettings(defaults: UserDefaults(suiteName: UUID().uuidString)!, keyStore: keyStore, environment: [:])
        return SettingsViewModel(settings: settings, isOnDeviceAvailable: { onDevice })
    }

    func test_init_loadsCurrentSettings() {
        let sut = makeSUT()

        XCTAssertEqual(sut.engine, .automatic)
        XCTAssertEqual(sut.modelName, AIDefaults.model)
        XCTAssertFalse(sut.hasStoredKey)
    }

    func test_applyEngine_persistsImmediately() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let settings = SystemAISettings(defaults: defaults, keyStore: KeyStoreFake(), environment: [:])
        let sut = SettingsViewModel(settings: settings)

        sut.applyEngine(.demo)

        XCTAssertEqual(settings.engine, .demo)
        XCTAssertEqual(sut.engine, .demo)
    }

    func test_save_storesKeyModelAndClearsDraft() {
        let store = KeyStoreFake()
        let sut = makeSUT(keyStore: store)
        sut.apiKeyDraft = "sk-1"
        sut.modelName = "vendor/model"

        sut.save()

        XCTAssertEqual(store.key, "sk-1")
        XCTAssertEqual(sut.apiKeyDraft, "")
        XCTAssertTrue(sut.saved)
        XCTAssertTrue(sut.hasStoredKey)
    }

    func test_save_whenModelEmpty_restoresDefaultModel() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let settings = SystemAISettings(defaults: defaults, keyStore: KeyStoreFake(), environment: [:])
        let sut = SettingsViewModel(settings: settings)
        sut.modelName = ""

        sut.save()

        XCTAssertEqual(settings.model, AIDefaults.model)
    }

    func test_save_whenDraftEmpty_keepsExistingKey() {
        let store = KeyStoreFake()
        store.key = "existing"
        let sut = makeSUT(keyStore: store)

        sut.save()

        XCTAssertEqual(store.key, "existing")
    }

    func test_removeKey_deletesStoredKey() {
        let store = KeyStoreFake()
        store.key = "existing"
        let sut = makeSUT(keyStore: store)

        sut.removeKey()

        XCTAssertNil(store.key)
        XCTAssertFalse(sut.hasStoredKey)
    }

    func test_onDeviceAvailable_reflectsInjectedAvailability() {
        XCTAssertTrue(makeSUT(onDevice: true).onDeviceAvailable)
        XCTAssertFalse(makeSUT(onDevice: false).onDeviceAvailable)
    }
}
