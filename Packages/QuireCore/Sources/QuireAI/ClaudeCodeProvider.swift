#if os(macOS)
import Foundation
import QuireDomain

/// Answers through the Claude Code CLI installed on this Mac, with the author's own login
/// and plan — no API key. Each request is one `claude -p` run:
///
/// - `--tools ""`: Claude can read nothing and change nothing; it only answers. Edits to the
///   document still come back as text and become reviewable proposals, like any provider.
/// - `--system-prompt`: Quire's prompts replace Claude Code's coding-agent prompt.
/// - `--setting-sources ""` and a scratch working directory: the user's hooks, status line
///   and project files don't leak into a writing assistant.
/// - `--no-session-persistence`: these runs don't clutter `claude --resume`.
/// - `stream-json`: carries the reply plus the plan's rate-limit windows, which feed the ring.
public struct ClaudeCodeProvider: AIUsageReporting {
    public let executable: URL
    public let configDirectory: String?

    public var isDemo: Bool { false }
    public var displayName: String { "Claude Code" }

    public init(executable: URL, configDirectory: String? = nil) {
        self.executable = executable
        self.configDirectory = configDirectory
    }

    /// Set up means: a path was given and something executable is there.
    public static func isUsable(path: String?) -> Bool {
        guard let path = path?.trimmingCharacters(in: .whitespaces), !path.isEmpty else { return false }
        return FileManager.default.isExecutableFile(atPath: expand(path))
    }

    public static func expand(_ path: String) -> String {
        (path.trimmingCharacters(in: .whitespaces) as NSString).expandingTildeInPath
    }

    /// Common install locations that exist on this Mac, for Settings' "Detectar".
    public static func candidates() -> [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let paths = ["\(home)/.local/bin/claude", "\(home)/.claude/local/claude",
                     "/opt/homebrew/bin/claude", "/usr/local/bin/claude", "\(home)/.npm-global/bin/claude",
                     "\(home)/.bun/bin/claude"]
        return paths.filter { FileManager.default.isExecutableFile(atPath: $0) }
    }

    public func complete(system: String, messages: [AIMessage]) async throws -> String {
        try await completeReportingUsage(system: system, messages: messages).reply
    }

    public func completeReportingUsage(system: String, messages: [AIMessage]) async throws -> (reply: String, usage: AIUsage?) {
        let arguments = ["-p", "--output-format", "stream-json", "--verbose", "--tools", "",
                         "--setting-sources", "", "--no-session-persistence", "--system-prompt", system]
        let output = try await run(arguments, input: Self.prompt(from: messages))
        var stream = ClaudeCodeStream()
        output.stdout.split(whereSeparator: \.isNewline).forEach { stream.consume(String($0)) }
        if let error = stream.errorMessage { throw Self.error(from: error) }
        guard let reply = stream.reply else {
            let detail = output.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw AIError.transport(detail.isEmpty ? "O Claude Code terminou sem responder." : "Claude Code: \(detail.prefix(240))")
        }
        guard !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AIError.emptyReply(reply) }
        return (reply, stream.reportedUsage)
    }

    /// Which account the configured `claude` is logged into (`claude auth status`), for
    /// Settings' "Testar". Throws a readable message when it isn't usable.
    public func accountDescription() async throws -> String {
        let output = try await run(["auth", "status"], input: "")
        guard let data = output.stdout.data(using: .utf8),
              let status = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw AIError.transport("O Claude Code não respondeu como esperado. \(output.stderr.prefix(160))")
        }
        guard status["loggedIn"] as? Bool == true else {
            throw AIError.transport("O Claude Code não está logado. Rode `claude` no Terminal e use /login.")
        }
        let email = status["email"] as? String ?? "conta desconhecida"
        let plan = (status["subscriptionType"] as? String).map { " · plano \($0.capitalized)" } ?? ""
        return email + plan
    }

    // MARK: Prompt

    /// `claude -p` takes one prompt. Earlier turns go in as a labelled transcript, the
    /// current request last — the same history the other providers get as messages.
    static func prompt(from messages: [AIMessage]) -> String {
        guard let last = messages.last else { return "" }
        let earlier = messages.dropLast()
        guard !earlier.isEmpty else { return last.content }
        let transcript = earlier.map { ($0.role == .user ? "Autora" : "Assistente") + ":\n" + $0.content }
            .joined(separator: "\n\n")
        return "Conversa até aqui:\n\n" + transcript + "\n\n---\n\n" + last.content
    }

    static func error(from message: String) -> AIError {
        if message.localizedCaseInsensitiveContains("not logged in") || message.contains("no_credential") {
            return .transport("O Claude Code não está logado nesta conta. Rode `claude` no Terminal e use /login.")
        }
        if message.localizedCaseInsensitiveContains("limit") {
            return .transport("O limite de uso do seu plano Claude foi atingido. \(message.prefix(160))")
        }
        return .transport("Claude Code: \(message.prefix(240))")
    }

    // MARK: Process

    private struct Output { var stdout: String; var stderr: String }

    private func run(_ arguments: [String], input: String) async throws -> Output {
        let path = Self.expand(executable.path)
        guard FileManager.default.isExecutableFile(atPath: path) else {
            throw AIError.transport("O Claude Code não foi encontrado em \(path). Confira o caminho em Ajustes (⌘,).")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.environment = environment()
        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Output, Error>) in
                // Drain both pipes concurrently: a full pipe buffer would block `claude` forever.
                let group = DispatchGroup()
                let collected = Collected()
                for (pipe, isError) in [(stdout, false), (stderr, true)] {
                    group.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        let data = pipe.fileHandleForReading.readDataToEndOfFile()
                        collected.set(String(decoding: data, as: UTF8.self), isError: isError)
                        group.leave()
                    }
                }
                process.terminationHandler = { _ in
                    group.notify(queue: .global()) { continuation.resume(returning: collected.output) }
                }
                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: AIError.transport("Não foi possível iniciar o Claude Code: \(error.localizedDescription)"))
                    return
                }
                stdin.fileHandleForWriting.write(Data(input.utf8))
                try? stdin.fileHandleForWriting.close()
            }
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }

    /// GUI apps start with a minimal PATH; give `claude` the usual tool locations, and
    /// point it at the chosen config directory (the account it uses).
    private func environment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let extra = ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin"]
        env["PATH"] = (extra + [env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"]).joined(separator: ":")
        if let directory = configDirectory?.trimmingCharacters(in: .whitespaces), !directory.isEmpty {
            env["CLAUDE_CONFIG_DIR"] = Self.expand(directory)
        } else {
            env.removeValue(forKey: "CLAUDE_CONFIG_DIR")
        }
        // Started from inside a Claude Code session (e.g. while developing Quire)? Don't
        // let that session's markers change how this child behaves.
        env.removeValue(forKey: "CLAUDECODE")
        env.removeValue(forKey: "CLAUDE_CODE_ENTRYPOINT")
        return env
    }

    private final class Collected: @unchecked Sendable {
        // Safe: every access goes through `lock`.
        private let lock = NSLock()
        private var stdout = "", stderr = ""

        func set(_ text: String, isError: Bool) {
            lock.withLock { if isError { stderr = text } else { stdout = text } }
        }

        var output: Output { lock.withLock { Output(stdout: stdout, stderr: stderr) } }
    }
}
#endif
