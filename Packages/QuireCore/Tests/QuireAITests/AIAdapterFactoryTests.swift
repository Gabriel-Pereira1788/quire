import XCTest
@testable import QuireAI

final class AIAdapterFactoryTests: XCTestCase {
    private struct Configuration: AIConfiguration {
        var engine: AIEngine
        var model = "test/model"
        var apiKey: String?
    }

    private func makeSUT(engine: AIEngine, apiKey: String? = nil, onDevice: Bool = false) -> AIAdapterFactory {
        AIAdapterFactory(configuration: Configuration(engine: engine, apiKey: apiKey), onDeviceAvailability: { onDevice })
    }

    func test_make_whenEngineIsDemo_returnsDemoEvenWithKey() {
        XCTAssertTrue(makeSUT(engine: .demo, apiKey: "k", onDevice: true).make() is DemoProvider)
    }

    func test_make_whenOnlineWithoutKey_fallsBackToDemo() {
        XCTAssertTrue(makeSUT(engine: .online).make() is DemoProvider)
    }

    func test_make_whenOnlineWithKey_returnsOpenRouterNamedAfterModel() {
        let provider = makeSUT(engine: .online, apiKey: "k").make()

        XCTAssertTrue(provider is OpenRouterProvider)
        XCTAssertEqual(provider.displayName, "test/model")
    }

    func test_make_whenOnDeviceUnavailable_fallsBackToDemo() {
        XCTAssertTrue(makeSUT(engine: .onDevice, onDevice: false).make() is DemoProvider)
    }

    func test_make_whenOnDeviceAvailable_returnsFoundationModels() {
        XCTAssertTrue(makeSUT(engine: .onDevice, onDevice: true).make() is FoundationModelsProvider)
    }

    func test_make_whenAutomaticWithKeyAndOnDevice_prefersOnline() {
        XCTAssertTrue(makeSUT(engine: .automatic, apiKey: "k", onDevice: true).make() is OpenRouterProvider)
    }

    func test_make_whenAutomaticWithoutKeyButOnDevice_usesOnDevice() {
        XCTAssertTrue(makeSUT(engine: .automatic, onDevice: true).make() is FoundationModelsProvider)
    }

    func test_make_whenAutomaticWithNothingAvailable_fallsBackToDemo() {
        XCTAssertTrue(makeSUT(engine: .automatic).make() is DemoProvider)
    }
}
