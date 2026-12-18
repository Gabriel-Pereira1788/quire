import Foundation
import QuireDomain
import QuireSync

/// The iPhone's way to Claude Code: the request goes sealed through quire-api to the
/// person's Mac, which runs the `claude` logged in there and sends the reply back. The
/// subscription's token never leaves the Mac.
public struct RemoteClaudeProvider: AIUsageReporting {
    public let isDemo = false
    public let displayName = "Claude Code do Mac"

    static let macOffline = "O Mac não está conectado. Abra o Quire no Mac (com o Claude Code configurado) e tente de novo."

    private let baseURL: URL
    private let tokens: SessionTokens
    private let keys: any AccountKeyProviding
    private let session: URLSession

    public init(baseURL: URL, tokens: SessionTokens, keys: any AccountKeyProviding, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.tokens = tokens
        self.keys = keys
        self.session = session
    }

    public func complete(system: String, messages: [AIMessage]) async throws -> String {
        try await completeReportingUsage(system: system, messages: messages).reply
    }

    public func completeReportingUsage(system: String, messages: [AIMessage]) async throws -> (reply: String, usage: AIUsage?) {
        let cipher = RelayCipher(accountKey: try await reach { try await keys.accountKey() })
        let request = RelayRequest(id: UUID(), sentAt: Date(), system: system, messages: messages)
        let sealed = try cipher.seal(request, as: .request)
        do {
            return try await ask(sealed, id: request.id, cipher: cipher, token: try await reach { try await tokens.current() })
        } catch is SessionRefused {
            tokens.discard()
            do {
                return try await ask(sealed, id: request.id, cipher: cipher, token: try await reach { try await tokens.current() })
            } catch is SessionRefused {
                throw AIError.unavailable("O servidor do Quire recusou a sessão deste aparelho.")
            }
        }
    }

    // MARK: Private

    private struct SessionRefused: Error {}

    /// Sends one request and reads the event stream until it settles.
    private func ask(_ sealed: String, id: UUID, cipher: RelayCipher, token: String) async throws -> (reply: String, usage: AIUsage?) {
        var request = URLRequest(url: RelayEndpoints.requests(base: baseURL), timeoutInterval: 90)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(["data": sealed])

        let (bytes, response) = try await reach { try await session.bytes(for: request) }
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: break
        case 401: throw SessionRefused()
        case 503: throw AIError.unavailable(Self.macOffline)
        case let status: throw AIError.http(status, "")
        }

        do {
            for try await line in bytes.lines where line.hasPrefix("data: ") {
                let event = try JSONDecoder().decode(StreamEvent.self, from: Data(line.dropFirst(6).utf8))
                if let settled = try Self.settle(event, id: id, cipher: cipher) { return settled }
            }
        } catch let error as AIError {
            throw error
        } catch let error where Self.isCancellation(error) {
            throw CancellationError()
        } catch {
            throw AIError.unavailable("A conexão com o Mac caiu. \(error.localizedDescription)")
        }
        throw AIError.badResponse
    }

    /// The reply for a terminal event, an error for a failed one, `nil` to keep reading.
    static func settle(_ event: StreamEvent, id: UUID, cipher: RelayCipher) throws -> (reply: String, usage: AIUsage?)? {
        switch event.type {
        case "done":
            guard let data = event.data, let reply = try? cipher.open(RelayReply.self, from: data, as: .reply),
                  reply.requestID == id else { throw AIError.badResponse }
            return (reply.text, reply.usage)
        case "failed":
            let failure = event.data.flatMap { try? cipher.open(RelayFailure.self, from: $0, as: .failure) }
            throw AIError.remote(failure?.message ?? "")
        case "host_gone":
            throw AIError.unavailable("O Mac desconectou antes de responder.")
        case "timeout":
            throw AIError.transport("O Mac demorou demais para responder.")
        default:
            return nil
        }
    }

    /// Runs a step that needs the network or iCloud; failing to reach either means another
    /// provider may answer instead (`AIError.unavailable`).
    private func reach<T>(_ step: () async throws -> T) async throws -> T {
        do {
            return try await step()
        } catch let error where Self.isCancellation(error) {
            throw CancellationError()
        } catch {
            throw AIError.unavailable("Sem conexão com o servidor do Quire. \(error.localizedDescription)")
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }
}
