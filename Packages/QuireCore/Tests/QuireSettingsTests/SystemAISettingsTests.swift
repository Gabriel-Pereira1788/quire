import QuireAI
import XCTest
@testable import QuireSettings

final class SystemAISettingsTests: XCTestCase {
    private final class KeyStoreFake: APIKeyStoring {
        var key: String?
        func read() -> String? { key }
        func write(_ key: String) { self.key = key }
        func delete() { key = nil }
    }

    private func makeDefaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
    }

    private func makeSUT(keyStore: KeyStoreFake = KeyStoreFake(), environment: [String: String] = [:]) throws -> SystemAISettings {
        let defaults = try makeDefaults()
        return SystemAISettings(defaults: defaults, keyStore: keyStore, environment: environment)
    }

    func test_engine_whenNothingStored_defaultsToAutomatic() throws {
        XCTAssertEqual(try makeSUT().engine, .automatic)
    }

    func test_engine_whenSet_roundTrips() throws {
        let sut = try makeSUT()

        sut.engine = .onDevice

        XCTAssertEqual(sut.engine, .onDevice)
    }

    func test_engine_whenStoredValueIsUnknown_defaultsToAutomatic() throws {
        let defaults = try makeDefaults()
        defaults.set("nonsense", forKey: "ai.engine")
        let sut = SystemAISettings(defaults: defaults, keyStore: KeyStoreFake(), environment: [:])

        XCTAssertEqual(sut.engine, .automatic)
    }

    func test_model_whenNothingStored_usesDefaultModel() throws {
        XCTAssertEqual(try makeSUT().model, AIDefaults.model)
    }

    func test_apiKey_whenEnvironmentAndKeychainBothSet_environmentWins() throws {
        let store = KeyStoreFake()
        store.key = "from-keychain"
        let sut = try makeSUT(keyStore: store, environment: ["OPENROUTER_API_KEY": "from-env"])

        XCTAssertEqual(sut.apiKey, "from-env")
        XCTAssertTrue(sut.isKeyFromEnvironment)
    }

    func test_apiKey_whenEnvironmentEmpty_fallsBackToKeychain() throws {
        let store = KeyStoreFake()
        store.key = "from-keychain"
        let sut = try makeSUT(keyStore: store, environment: ["OPENROUTER_API_KEY": ""])

        XCTAssertEqual(sut.apiKey, "from-keychain")
        XCTAssertFalse(sut.isKeyFromEnvironment)
    }

    func test_setAPIKey_whenNilOrEmpty_deletesStoredKey() throws {
        let store = KeyStoreFake()
        let sut = try makeSUT(keyStore: store)
        sut.setAPIKey("abc")
        XCTAssertEqual(store.key, "abc")

        sut.setAPIKey("")

        XCTAssertNil(store.key)
    }
}

final class SystemAISettingsClaudeTests: XCTestCase {
    func test_claudePathAndConfig_roundTripAndBlankClears() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
        let sut = SystemAISettings(defaults: defaults, environment: [:])

        sut.claudePath = " /Users/me/.local/bin/claude "
        sut.claudeConfigDirectory = "~/.claude-personal"

        XCTAssertEqual(sut.claudePath, "/Users/me/.local/bin/claude")
        XCTAssertEqual(sut.claudeConfigDirectory, "~/.claude-personal")

        sut.claudePath = "  "
        XCTAssertNil(sut.claudePath)
    }
}
