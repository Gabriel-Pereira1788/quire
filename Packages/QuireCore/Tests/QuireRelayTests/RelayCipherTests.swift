import QuireDomain
import XCTest
@testable import QuireRelay

final class RelayCipherTests: XCTestCase {
    private let request = RelayRequest(id: UUID(), sentAt: Date(timeIntervalSince1970: 1_800_000_000),
                                       system: "Você revisa textos.", messages: [AIMessage(role: .user, content: "Segredo do livro")])

    func test_roundTrip_withTheSameAccountKey() throws {
        let sealed = try RelayCipher(accountKey: "conta-a").seal(request, as: .request)

        XCTAssertEqual(try RelayCipher(accountKey: "conta-a").open(RelayRequest.self, from: sealed, as: .request), request)
    }

    func test_sealedText_hidesThePlaintext() throws {
        let sealed = try RelayCipher(accountKey: "conta-a").seal(request, as: .request)
        let bytes = try XCTUnwrap(Data(base64Encoded: sealed))

        XCTAssertNil(String(data: bytes, encoding: .utf8)?.range(of: "Segredo"))
        XCTAssertNotEqual(try RelayCipher(accountKey: "conta-a").seal(request, as: .request), sealed, "nonce must differ")
    }

    func test_anotherAccountKey_cannotOpen() throws {
        let sealed = try RelayCipher(accountKey: "conta-a").seal(request, as: .request)

        XCTAssertThrowsError(try RelayCipher(accountKey: "conta-b").open(RelayRequest.self, from: sealed, as: .request))
    }

    func test_aMessageSealedForOnePurpose_cannotPassAsAnother() throws {
        let cipher = RelayCipher(accountKey: "conta-a")
        let sealed = try cipher.seal(RelayFailure(message: "x"), as: .failure)

        XCTAssertThrowsError(try cipher.open(RelayFailure.self, from: sealed, as: .reply))
    }

    func test_tamperedOrGarbageData_isRefused() throws {
        let cipher = RelayCipher(accountKey: "conta-a")
        var bytes = try XCTUnwrap(Data(base64Encoded: try cipher.seal(request, as: .request)))
        bytes[bytes.count - 1] ^= 0x01

        XCTAssertThrowsError(try cipher.open(RelayRequest.self, from: bytes.base64EncodedString(), as: .request))
        XCTAssertThrowsError(try cipher.open(RelayRequest.self, from: "não é base64", as: .request))
    }
}
