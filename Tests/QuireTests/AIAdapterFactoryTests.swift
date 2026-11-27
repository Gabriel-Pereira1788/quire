import XCTest
@testable import Quire

/// Characterization tests for engine selection. `AISettings` is backed by `UserDefaults.standard`
/// today, so the engine is saved and restored around each test (removed once settings are injectable).
final class AIAdapterFactoryTests: XCTestCase {
    private var savedEngine: String?
    private let engineKey = "ai.engine"

    override func setUp() {
        super.setUp()
        savedEngine = UserDefaults.standard.string(forKey: engineKey)
    }

    override func tearDown() {
        if let savedEngine {
            UserDefaults.standard.set(savedEngine, forKey: engineKey)
        } else {
            UserDefaults.standard.removeObject(forKey: engineKey)
        }
        super.tearDown()
    }

    func test_make_whenEngineIsDemo_returnsDemoProvider() {
        AISettings.engine = .demo

        let provider = AIAdapterFactory.make()

        XCTAssertTrue(provider is DemoProvider)
        XCTAssertTrue(provider.isDemo)
    }

    func test_make_whenOnlineWithoutKey_fallsBackToDemo() throws {
        try XCTSkipIf(AISettings.apiKey != nil, "A real OpenRouter key is configured on this machine")
        AISettings.engine = .online

        XCTAssertTrue(AIAdapterFactory.make() is DemoProvider)
    }

    func test_make_whenOnlineWithKey_returnsOpenRouterProvider() throws {
        try XCTSkipIf(AISettings.apiKey == nil, "No OpenRouter key available")
        AISettings.engine = .online

        XCTAssertTrue(AIAdapterFactory.make() is OpenRouterProvider)
    }

    func test_make_whenOnDeviceUnavailable_fallsBackToDemo() throws {
        try XCTSkipIf(AIAdapterFactory.isOnDeviceAvailable, "On-device model is available on this machine")
        AISettings.engine = .onDevice

        XCTAssertTrue(AIAdapterFactory.make() is DemoProvider)
    }

    func test_engine_whenNothingStored_defaultsToAutomatic() {
        UserDefaults.standard.removeObject(forKey: engineKey)

        XCTAssertEqual(AISettings.engine, .automatic)
    }

    func test_engine_whenStoredValueIsUnknown_defaultsToAutomatic() {
        UserDefaults.standard.set("nonsense", forKey: engineKey)

        XCTAssertEqual(AISettings.engine, .automatic)
    }

    func test_engine_whenSet_roundTrips() {
        AISettings.engine = .onDevice

        XCTAssertEqual(AISettings.engine, .onDevice)
    }
}
