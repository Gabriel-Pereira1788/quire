import QuireAI
import XCTest
@testable import Quire

final class SystemAISettingsTests: XCTestCase {
    private final class KeyStoreFake: APIKeyStoring {
        var key: String?
        func read() -> String? { key }
        func write(_ key: String) { self.key = key }
        func delete() { key = nil }
    }

    private func makeSUT(keyStore: KeyStoreFake = KeyStoreFake(), environment: [String: String] = [:]) -> SystemAISettings {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        return SystemAISettings(defaults: defaults, keyStore: keyStore, environment: environment)
    }

    func test_engine_whenNothingStored_defaultsToAutomatic() {
        XCTAssertEqual(makeSUT().engine, .automatic)
    }

    func test_engine_whenSet_roundTrips() {
        let sut = makeSUT()

        sut.engine = .onDevice

        XCTAssertEqual(sut.engine, .onDevice)
    }

    func test_engine_whenStoredValueIsUnknown_defaultsToAutomatic() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defaults.set("nonsense", forKey: "ai.engine")
        let sut = SystemAISettings(defaults: defaults, keyStore: KeyStoreFake(), environment: [:])

        XCTAssertEqual(sut.engine, .automatic)
    }

    func test_model_whenNothingStored_usesDefaultModel() {
        XCTAssertEqual(makeSUT().model, AIDefaults.model)
    }

    func test_apiKey_whenEnvironmentAndKeychainBothSet_environmentWins() {
        let store = KeyStoreFake()
        store.key = "from-keychain"
        let sut = makeSUT(keyStore: store, environment: ["OPENROUTER_API_KEY": "from-env"])

        XCTAssertEqual(sut.apiKey, "from-env")
        XCTAssertTrue(sut.isKeyFromEnvironment)
    }

    func test_apiKey_whenEnvironmentEmpty_fallsBackToKeychain() {
        let store = KeyStoreFake()
        store.key = "from-keychain"
        let sut = makeSUT(keyStore: store, environment: ["OPENROUTER_API_KEY": ""])

        XCTAssertEqual(sut.apiKey, "from-keychain")
        XCTAssertFalse(sut.isKeyFromEnvironment)
    }

    func test_setAPIKey_whenNilOrEmpty_deletesStoredKey() {
        let store = KeyStoreFake()
        let sut = makeSUT(keyStore: store)
        sut.setAPIKey("abc")
        XCTAssertEqual(store.key, "abc")

        sut.setAPIKey("")

        XCTAssertNil(store.key)
    }
}
