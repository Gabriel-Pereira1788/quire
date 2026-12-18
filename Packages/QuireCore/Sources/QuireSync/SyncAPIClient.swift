import Foundation

public enum SyncError: LocalizedError, Equatable {
    case notConfigured(String)
    case unauthorized
    case http(Int)
    case transport(String)

    public var errorDescription: String? {
        switch self {
        case .notConfigured(let reason): return reason
        case .unauthorized: return "O servidor recusou a sessão."
        case .http(let code): return "O servidor de sincronização respondeu \(code)."
        case .transport(let message): return "Sem conexão com o servidor de sincronização. \(message)"
        }
    }
}

/// HTTP client for quire-api. Stateless apart from the bearer token it is given.
public struct SyncAPIClient: Sendable {
    public enum WriteResult<Value: Sendable>: Sendable {
        case saved(Value)
        /// The server holds another version (`nil` when the id doesn't exist there).
        case conflict(Value?)
    }

    public let baseURL: URL
    private let session: URLSession

    public init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    public func createSession(accountKey: String) async throws -> String {
        struct Body: Encodable { let accountKey: String }
        struct Reply: Decodable { let token: String }
        let (data, status) = try await send("POST", "v1/sessions", body: Body(accountKey: accountKey), token: nil)
        guard status == 201 || status == 200 else { throw SyncError.http(status) }
        return try SyncDates.decoder().decode(Reply.self, from: data).token
    }

    func documents(since cursor: Int, token: String) async throws -> DocumentPage {
        try await page("v1/documents?since=\(cursor)&limit=200", token: token)
    }

    func folders(since cursor: Int, token: String) async throws -> FolderPage {
        try await page("v1/folders?since=\(cursor)&limit=200", token: token)
    }

    func put(document id: UUID, _ body: SaveDocument, token: String) async throws -> WriteResult<RemoteDocument> {
        try await write("v1/documents/\(id.uuidString.lowercased())", body: body, token: token)
    }

    func put(folder id: UUID, _ body: SaveFolder, token: String) async throws -> WriteResult<RemoteFolder> {
        try await write("v1/folders/\(id.uuidString.lowercased())", body: body, token: token)
    }

    // MARK: Private

    private struct Conflict<Value: Decodable>: Decodable { let current: Value? }

    private func page<Page: Decodable>(_ path: String, token: String) async throws -> Page {
        let (data, status) = try await send("GET", path, body: Optional<String>.none, token: token)
        try check(status)
        return try SyncDates.decoder().decode(Page.self, from: data)
    }

    private func write<Body: Encodable, Value: Decodable & Sendable>(_ path: String, body: Body, token: String) async throws -> WriteResult<Value> {
        let (data, status) = try await send("PUT", path, body: body, token: token)
        if status == 409 { return .conflict(try SyncDates.decoder().decode(Conflict<Value>.self, from: data).current) }
        try check(status)
        return .saved(try SyncDates.decoder().decode(Value.self, from: data))
    }

    private func check(_ status: Int) throws {
        if status == 401 { throw SyncError.unauthorized }
        guard (200..<300).contains(status) else { throw SyncError.http(status) }
    }

    private func send<Body: Encodable>(_ method: String, _ path: String, body: Body?, token: String?) async throws -> (Data, Int) {
        guard let url = URL(string: path, relativeTo: baseURL) else { throw SyncError.notConfigured("Endereço do servidor inválido.") }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = method
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try SyncDates.encoder().encode(body)
        }
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw SyncError.transport(error.localizedDescription)
        }
    }
}
