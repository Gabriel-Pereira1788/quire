import XCTest
@testable import QuireDomain

final class DomainTests: XCTestCase {
    private func makeProposal(intentRaw: String = "improves") -> Proposal {
        Proposal(id: UUID(), action: "improve", location: 4, length: 9, original: "a", revised: "b",
                 notes: [], intentRaw: intentRaw, status: .pending, isDemo: false)
    }

    func test_proposalRange_usesLocationAndLength() {
        XCTAssertEqual(makeProposal().range, NSRange(location: 4, length: 9))
    }

    func test_proposalIntent_whenRawIsReorders_isReorders() {
        XCTAssertEqual(makeProposal(intentRaw: "reorders").intent, .reorders)
    }

    func test_proposalIntent_whenRawIsUnknown_defaultsToImproves() {
        XCTAssertEqual(makeProposal(intentRaw: "whatever").intent, .improves)
    }

    func test_chatMessage_whenEncodedAndDecoded_isEquivalent() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let message = ChatMessage(id: UUID(), role: .assistant, text: "Hi", proposal: makeProposal(), isDemo: true, date: date)

        let decoded = try JSONDecoder().decode(ChatMessage.self, from: JSONEncoder().encode(message))

        XCTAssertEqual(decoded, message)
    }

    func test_aiErrorDescription_whenHTTP_truncatesBodyTo160Characters() {
        let error = AIError.http(500, String(repeating: "x", count: 400))

        XCTAssertEqual(error.errorDescription, "O provedor respondeu 500. " + String(repeating: "x", count: 160))
    }

    func test_intentKindTitle_coversEveryCase() {
        XCTAssertEqual([IntentKind.improves, .reorders, .newIdea, .question].map(\.title),
                       ["Melhora a redação", "Reorganiza sua ideia", "Introduz uma ideia nova", "Pergunta para você"])
    }

    func test_characterCount_countsEveryGraphemeIncludingSpaces() {
        XCTAssertEqual(TextMetrics.characterCount("a é ok"), 6)
    }

    func test_characterCount_whenEmpty_isZero() {
        XCTAssertEqual(TextMetrics.characterCount(""), 0)
    }
}
