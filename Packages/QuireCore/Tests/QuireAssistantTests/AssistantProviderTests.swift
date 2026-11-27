import Combine
import QuireAI
import QuireDomain
import XCTest
@testable import QuireAssistant

// Which provider the view model uses and why it explains a demo fallback.

@MainActor
final class AssistantProviderTests: AssistantTestCase {
    func test_isDemo_whenEngineIsDemo_isTrueWithReason() {
        let sut = makeProviderSUT()

        XCTAssertTrue(sut.isDemo)
        XCTAssertEqual(sut.demoReason, "O modo demonstração está ativado em Ajustes (⌘,).")
    }

    func test_demoReason_whenOnlineWithoutKey_blamesMissingKey() {
        let sut = makeProviderSUT(configuration: TestConfiguration(engine: .online))

        XCTAssertEqual(sut.demoReason,
                       "Nenhuma chave de API do OpenRouter está configurada. Adicione uma em Ajustes (⌘,).")
    }

    func test_demoReason_whenUsingRealProvider_isNil() {
        let sut = AssistantViewModel(configuration: TestConfiguration(), conversations: ConversationStoreFake(),
                                  makeProvider: { ProviderSpy() })

        XCTAssertNil(sut.demoReason)
    }

    func test_reloadProvider_whenFactoryChanges_swapsProvider() {
        var useSpy = false
        let spy = ProviderSpy()
        let sut = AssistantViewModel(configuration: TestConfiguration(), conversations: ConversationStoreFake(),
                                  makeProvider: { useSpy ? (spy as AIProvider) : DemoProvider(latency: .zero) })
        XCTAssertTrue(sut.isDemo)

        useSpy = true
        sut.reloadProvider()

        XCTAssertFalse(sut.isDemo)
    }
}
