import QuireDomain
import XCTest
@testable import QuireAI

final class OpenRouterProviderTests: XCTestCase {
    override func tearDown() {
        URLProtocolStub.handler = nil
        super.tearDown()
    }

    private func makeSUT() -> OpenRouterProvider {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [URLProtocolStub.self]
        return OpenRouterProvider(apiKey: "secret", model: "test/model", session: URLSession(configuration: configuration))
    }

    private func stub(status: Int, body: String) {
        URLProtocolStub.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return (response, Data(body.utf8))
        }
    }

    func test_complete_whenSuccessful_returnsFirstChoiceContent() async throws {
        stub(status: 200, body: #"{"choices":[{"message":{"content":"Hello there"}}]}"#)

        let reply = try await makeSUT().complete(system: "sys", messages: [AIMessage(role: .user, content: "Hi")])

        XCTAssertEqual(reply, "Hello there")
    }

    func test_complete_sendsAuthHeaderModelAndSystemPlusMessages() async throws {
        stub(status: 200, body: #"{"choices":[{"message":{"content":"ok"}}]}"#)

        _ = try await makeSUT().complete(system: "sys", messages: [AIMessage(role: .user, content: "Hi")])

        let request = try XCTUnwrap(URLProtocolStub.lastRequest)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "authorization"), "Bearer secret")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: URLProtocolStub.lastBody) as? [String: Any])
        XCTAssertEqual(body["model"] as? String, "test/model")
        let messages = try XCTUnwrap(body["messages"] as? [[String: String]])
        XCTAssertEqual(messages.map { $0["role"] }, ["system", "user"])
        XCTAssertEqual(messages.map { $0["content"] }, ["sys", "Hi"])
    }

    func test_complete_whenServerReturnsErrorMessage_throwsHTTPErrorWithThatMessage() async {
        stub(status: 401, body: #"{"error":{"message":"Invalid key"}}"#)

        do {
            _ = try await makeSUT().complete(system: "s", messages: [])
            XCTFail("expected an error")
        } catch let AIError.http(code, message) {
            XCTAssertEqual(code, 401)
            XCTAssertEqual(message, "Invalid key")
        } catch {
            XCTFail("unexpected error \(error)")
        }
    }

    func test_complete_whenErrorBodyIsNotJSON_throwsHTTPErrorWithRawBody() async {
        stub(status: 502, body: "bad gateway")

        do {
            _ = try await makeSUT().complete(system: "s", messages: [])
            XCTFail("expected an error")
        } catch let AIError.http(code, message) {
            XCTAssertEqual(code, 502)
            XCTAssertEqual(message, "bad gateway")
        } catch {
            XCTFail("unexpected error \(error)")
        }
    }

    func test_complete_whenChoicesMissing_throwsBadResponse() async {
        stub(status: 200, body: #"{"choices":[]}"#)

        do {
            _ = try await makeSUT().complete(system: "s", messages: [])
            XCTFail("expected an error")
        } catch AIError.badResponse {
        } catch {
            XCTFail("unexpected error \(error)")
        }
    }

    func test_complete_whenContentEmpty_throwsEmptyReply() async {
        stub(status: 200, body: #"{"choices":[{"message":{"content":""}}]}"#)

        do {
            _ = try await makeSUT().complete(system: "s", messages: [])
            XCTFail("expected an error")
        } catch AIError.emptyReply {
        } catch {
            XCTFail("unexpected error \(error)")
        }
    }

    func test_complete_whenTransportFails_throwsTransportError() async {
        URLProtocolStub.handler = { _ in throw URLError(.notConnectedToInternet) }

        do {
            _ = try await makeSUT().complete(system: "s", messages: [])
            XCTFail("expected an error")
        } catch AIError.transport {
        } catch {
            XCTFail("unexpected error \(error)")
        }
    }

    func test_complete_whenContentIsAListOfParts_joinsTheText() async throws {
        stub(status: 200, body: #"{"choices":[{"message":{"content":[{"type":"text","text":"Olá "},{"type":"text","text":"mundo"}]}}]}"#)

        let text = try await makeSUT().complete(system: "s", messages: [])

        XCTAssertEqual(text, "Olá mundo")
    }

    func test_complete_whenErrorInsideA200_throwsHTTPWithItsMessage() async {
        stub(status: 200, body: #"{"error":{"code":402,"message":"no credits"}}"#)

        do {
            _ = try await makeSUT().complete(system: "s", messages: [])
            XCTFail("expected an error")
        } catch AIError.http(let code, let message) {
            XCTAssertEqual([String(code), message], ["402", "no credits"])
        } catch {
            XCTFail("unexpected error \(error)")
        }
    }
}
