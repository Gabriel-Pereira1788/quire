// A provider that reports usage (Claude Code) feeds the assistant's ring; others leave it empty.

import QuireAI
import QuireDomain
import XCTest
@testable import QuireAssistant

@MainActor
final class AssistantUsageTests: AssistantTestCase {
    private struct ReportingProvider: AIUsageReporting {
        let usage: AIUsage
        let isDemo = false
        let displayName = "reporting"

        func complete(system: String, messages: [AIMessage]) async throws -> String { "oi" }
        func completeReportingUsage(system: String, messages: [AIMessage]) async throws -> (reply: String, usage: AIUsage?) {
            ("oi", usage)
        }
    }

    func test_send_withReportingProvider_publishesUsage() async {
        let reported = AIUsage(sessionUsedPercent: 40)
        let (sut, _) = makeSUT(provider: ReportingProvider(usage: reported))
        sut.draft = "olá"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertEqual(sut.usage, reported)
        XCTAssertEqual(sut.messages.last?.text, "oi")
    }

    func test_send_withOrdinaryProvider_leavesUsageEmpty() async {
        let (sut, _) = makeSUT(provider: ProviderSpy())
        sut.draft = "olá"

        sut.send(title: "T", body: "B")
        await waitUntilIdle(sut)

        XCTAssertNil(sut.usage)
    }

    func test_demoReason_forClaudeCodeWithoutPath_pointsToSettings() {
        let sut = AssistantViewModel(configuration: TestConfiguration(engine: .claudeCode),
                                     conversations: ConversationStoreFake(),
                                     makeProvider: { DemoProvider(latency: .zero) })

        XCTAssertEqual(sut.demoReason, "O caminho do Claude Code não está configurado. Informe-o em Ajustes (⌘,).")
    }
}
