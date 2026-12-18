import Combine
import Foundation
import QuireDomain
import QuireSync

/// The Mac's side of the relay: keeps a WebSocket open to quire-api and answers the
/// iPhone's sealed requests with the Claude Code logged in on this Mac. Reconnects on its
/// own, with backoff, after sleep, network changes or a server restart.
@MainActor
public final class RelayHost: ObservableObject {
    public enum Status: Equatable {
        case off
        case connecting
        case online
        case waiting(String)

        /// One line for Ajustes.
        public var text: String {
            switch self {
            case .off: return "Desligado."
            case .connecting: return "Conectando…"
            case .online: return "Pronto para atender o iPhone."
            case .waiting(let reason): return reason
            }
        }
    }

    /// Runs one request: the system prompt and messages the iPhone sent.
    public typealias Answer = @Sendable (_ system: String, _ messages: [AIMessage]) async throws -> (reply: String, usage: AIUsage?)

    @Published public private(set) var status: Status = .off
    /// Called on the main actor with the usage each answered request reports, so the Mac's
    /// own ring follows what the iPhone spends.
    public var onUsage: ((AIUsage) -> Void)?

    /// A replayed request older than this is refused; generous for clocks a bit apart.
    static let maxRequestAge: TimeInterval = 600

    private let baseURL: URL
    private let tokens: SessionTokens
    private let keys: any AccountKeyProviding
    private let deviceID: UUID
    private let name: String
    private let answer: Answer
    private let session: URLSession
    private var loop: Task<Void, Never>?
    private var socket: URLSessionWebSocketTask?
    private var cipher: RelayCipher?
    private var running: [String: Task<Void, Never>] = [:]
    private var seen = RecentIDs(limit: 500)
    private var lastUsage: AIUsage?
    private var failures = 0

    public init(baseURL: URL, tokens: SessionTokens, keys: any AccountKeyProviding, deviceID: UUID, name: String,
                session: URLSession = .shared, answer: @escaping Answer) {
        self.baseURL = baseURL
        self.tokens = tokens
        self.keys = keys
        self.deviceID = deviceID
        self.name = name
        self.session = session
        self.answer = answer
    }

    public func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in await self?.run() }
    }

    public func stop() {
        loop?.cancel()
        loop = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        running.values.forEach { $0.cancel() }
        running = [:]
        status = .off
    }

    /// Tells the iPhone how much of the plan is left, sealed like everything else.
    public func report(_ usage: AIUsage?) {
        guard let usage else { return }
        lastUsage = usage
        sendUsage()
    }

    // MARK: Connection

    private func run() async {
        while !Task.isCancelled {
            status = .connecting
            do {
                try await connectAndServe()
            } catch is CancellationError {
                break
            } catch HostFailure.unauthorized {
                tokens.discard()
                status = .waiting("O servidor recusou a sessão. Tentando de novo…")
            } catch let error as SyncError {
                // iCloud off, unsigned build, server down: its own words say what to fix.
                status = .waiting(error.localizedDescription)
            } catch {
                status = .waiting("Sem conexão com o servidor. Tentando de novo…")
            }
            guard !Task.isCancelled else { break }
            failures += 1
            try? await Task.sleep(for: .seconds(Self.backoff(after: failures)))
        }
    }

    private func connectAndServe() async throws {
        let token = try await tokens.current()
        cipher = RelayCipher(accountKey: try await keys.accountKey())
        guard let url = RelayEndpoints.connect(base: baseURL, deviceID: deviceID, name: name) else {
            throw HostFailure.badURL
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let task = session.webSocketTask(with: request)
        task.maximumMessageSize = 4 * 1024 * 1024
        socket = task
        task.resume()
        defer {
            task.cancel(with: .goingAway, reason: nil)
            if socket === task { socket = nil }
        }

        do {
            try await Self.ping(task)
        } catch {
            if (task.response as? HTTPURLResponse)?.statusCode == 401 { throw HostFailure.unauthorized }
            throw error
        }
        status = .online
        failures = 0
        sendUsage()

        while !Task.isCancelled {
            if case .string(let text) = try await task.receive() { handle(text) }
        }
        throw CancellationError()
    }

    // MARK: Requests

    private func handle(_ text: String) {
        guard let command = try? JSONDecoder().decode(HostCommand.self, from: Data(text.utf8)) else { return }
        switch command.type {
        case "request": serve(command)
        case "cancel": running.removeValue(forKey: command.requestId)?.cancel()
        default: break
        }
    }

    private func serve(_ command: HostCommand) {
        let id = command.requestId
        guard let cipher, let data = command.data,
              let request = try? cipher.open(RelayRequest.self, from: data, as: .request) else {
            return fail(id, "O Mac não conseguiu abrir o pedido. Confira se os dois aparelhos usam o mesmo iCloud.")
        }
        guard abs(request.sentAt.timeIntervalSinceNow) < Self.maxRequestAge, seen.insert(request.id) else {
            return fail(id, "Pedido repetido ou antigo demais.")
        }
        let answer = answer
        running[id] = Task { [weak self] in
            let result: Result<(reply: String, usage: AIUsage?), Error>
            do {
                result = .success(try await answer(request.system, request.messages))
            } catch {
                result = .failure(error)
            }
            self?.finish(id, request: request, result: result)
        }
    }

    private func finish(_ id: String, request: RelayRequest, result: Result<(reply: String, usage: AIUsage?), Error>) {
        // Cancelled: the iPhone gave up and the server already forgot this request.
        guard running.removeValue(forKey: id) != nil else { return }
        switch result {
        case .success(let output):
            if let usage = output.usage {
                lastUsage = usage
                onUsage?(usage)
            }
            let reply = RelayReply(requestID: request.id, text: output.reply, usage: output.usage)
            guard let sealed = try? cipher?.seal(reply, as: .reply) else { return }
            send(HostMessage(type: "done", requestId: id, data: sealed))
        case .failure(let error):
            fail(id, error.localizedDescription)
        }
    }

    private func fail(_ id: String, _ message: String) {
        guard let sealed = try? cipher?.seal(RelayFailure(message: message), as: .failure) else { return }
        send(HostMessage(type: "failed", requestId: id, data: sealed))
    }

    private func sendUsage() {
        guard let lastUsage, let sealed = try? cipher?.seal(lastUsage, as: .usage) else { return }
        send(HostMessage(type: "usage", requestId: nil, data: sealed))
    }

    private func send(_ message: HostMessage) {
        guard let socket, let data = try? JSONEncoder().encode(message),
              let text = String(data: data, encoding: .utf8) else { return }
        socket.send(.string(text)) { _ in }
    }

    // MARK: Helpers

    private enum HostFailure: Error {
        case unauthorized
        case badURL
    }

    /// 2, 4, 8… seconds, capped at a minute.
    nonisolated static func backoff(after failures: Int) -> Double {
        min(pow(2, Double(min(failures, 6))), 60)
    }

    /// Resolves once the server answers a ping: the upgrade went through.
    private static func ping(_ task: URLSessionWebSocketTask) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            task.sendPing { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
    }
}

/// The last `limit` request ids, to refuse a replay without growing forever.
struct RecentIDs {
    private let limit: Int
    private var order: [UUID] = []
    private var members: Set<UUID> = []

    init(limit: Int) { self.limit = limit }

    /// `false` when the id was already there.
    mutating func insert(_ id: UUID) -> Bool {
        guard members.insert(id).inserted else { return false }
        order.append(id)
        if order.count > limit { members.remove(order.removeFirst()) }
        return true
    }
}
