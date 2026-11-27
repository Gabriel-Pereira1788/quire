// Which notice the assistant shows: offline only matters for an online AI, and it wins over demo.

import XCTest
@testable import Quire

final class AssistantNoticeTests: XCTestCase {
    func test_current_whenOfflineWithAnOnlineAI_saysOffline() {
        XCTAssertEqual(AssistantNotice.current(isDemo: false, usesNetwork: true, isOnline: false), .offline)
    }

    func test_current_whenOfflineButTheAIIsOnDevice_staysQuiet() {
        XCTAssertNil(AssistantNotice.current(isDemo: false, usesNetwork: false, isOnline: false))
    }

    func test_current_whenInDemoMode_saysDemoEvenOffline() {
        XCTAssertEqual(AssistantNotice.current(isDemo: true, usesNetwork: false, isOnline: false), .demo)
    }

    func test_current_whenEverythingIsFine_showsNothing() {
        XCTAssertNil(AssistantNotice.current(isDemo: false, usesNetwork: true, isOnline: true))
    }

    func test_text_matchesTheDesignCopy() {
        XCTAssertEqual(AssistantNotice.offline.text, "Sem conexão. A IA online volta sozinha.")
        XCTAssertEqual(AssistantNotice.demo.text, "Modo demonstração. A IA não lê seu texto.")
    }
}
