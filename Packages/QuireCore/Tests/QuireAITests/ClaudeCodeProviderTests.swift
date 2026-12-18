// Claude Code as an AI provider: parsing its stream, and running a stand-in `claude`
// script so the whole process path is exercised without the real CLI or the network.

import QuireDomain
import XCTest
@testable import QuireAI

final class ClaudeCodeStreamTests: XCTestCase {
    // Trimmed from a real `claude -p --output-format stream-json --verbose` run.
    private let lines = [
        #"{"type":"system","subtype":"init","model":"claude-opus-5-5","session_id":"s"}"#,
        #"{"type":"assistant","message":{"model":"claude-opus-5-5","content":[{"type":"text","text":"ok"}],"usage":{"input_tokens":2,"cache_creation_input_tokens":4805,"cache_read_input_tokens":5193,"output_tokens":0}}}"#,
        #"{"type":"rate_limit_event","rate_limit_info":{"status":"allowed","resetsAt":1796922600,"rateLimitType":"five_hour","unifiedWindows":{"five_hour":{"utilization":0.39,"resetsAt":1796922600,"status":"allowed"},"seven_day":{"utilization":0.32,"resetsAt":1797328800,"status":"allowed"}}}}"#,
        #"{"type":"result","subtype":"success","is_error":false,"result":"ok","modelUsage":{"claude-haiku-5-5":{"contextWindow":200000},"claude-opus-5-5":{"contextWindow":1000000}}}"#
    ]

    func test_consume_readsReplyPlanWindowsAndContext() throws {
        var sut = ClaudeCodeStream()
        lines.forEach { sut.consume($0) }

        XCTAssertEqual(sut.reply, "ok")
        XCTAssertNil(sut.errorMessage)
        let usage = try XCTUnwrap(sut.reportedUsage)
        XCTAssertEqual(try XCTUnwrap(usage.sessionUsedPercent), 39, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(usage.weeklyUsedPercent), 32, accuracy: 0.001)
        XCTAssertEqual(usage.sessionResetsAt, Date(timeIntervalSince1970: 1_796_922_600))
        XCTAssertEqual(try XCTUnwrap(usage.contextUsedPercent), 1, accuracy: 0.001, "10 000 of 1M, main model's window")
        XCTAssertEqual(try XCTUnwrap(usage.remainingPercent), 61, accuracy: 0.001)
        XCTAssertEqual(usage.model, "claude-opus-5-5")
    }

    func test_consume_errorResult_isReportedNotReplied() {
        var sut = ClaudeCodeStream()
        sut.consume(#"{"type":"result","is_error":true,"api_error":"no_credential","result":"Not logged in · Please run /login"}"#)

        XCTAssertNil(sut.reply)
        XCTAssertEqual(sut.errorMessage, "Not logged in · Please run /login")
    }

    func test_consume_ignoresNoiseAndReportsNoUsageWhenNoneCame() {
        var sut = ClaudeCodeStream()
        sut.consume("not json")
        sut.consume(#"{"type":"result","is_error":false,"result":"oi"}"#)

        XCTAssertEqual(sut.reply, "oi")
        XCTAssertNil(sut.reportedUsage)
    }
}

final class ClaudeCodeProviderTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    /// A stand-in `claude`: records its arguments, stdin and CLAUDE_CONFIG_DIR, prints `stream`.
    private func makeFakeClaude(stream: [String]) throws -> URL {
        let script = directory.appendingPathComponent("claude")
        let body = stream.map { "printf '%s\\n' '\($0)'" }.joined(separator: "\n")
        let text = """
        #!/bin/sh
        printf '%s\\n' "$@" > "\(directory.path)/args"
        cat > "\(directory.path)/stdin"
        printf '%s' "$CLAUDE_CONFIG_DIR" > "\(directory.path)/config"
        \(body)
        """
        try text.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        return script
    }

    private func recorded(_ name: String) throws -> String {
        try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
    }

    func test_complete_runsWithoutToolsWithQuirePromptAndChosenAccount() async throws {
        let claude = try makeFakeClaude(stream: [
            #"{"type":"rate_limit_event","rate_limit_info":{"unifiedWindows":{"five_hour":{"utilization":0.5}}}}"#,
            #"{"type":"result","is_error":false,"result":"Resposta."}"#
        ])
        let sut = ClaudeCodeProvider(executable: claude, configDirectory: "/tmp/conta-pessoal")

        let (reply, usage) = try await sut.completeReportingUsage(
            system: "Prompt do Quire",
            messages: [AIMessage(role: .user, content: "Oi"), AIMessage(role: .assistant, content: "Olá"),
                       AIMessage(role: .user, content: "Melhore isto")])

        XCTAssertEqual(reply, "Resposta.")
        XCTAssertEqual(usage?.remainingPercent, 50)
        let args = try recorded("args").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        XCTAssertTrue(args.contains("-p"))
        XCTAssertEqual(args[try XCTUnwrap(args.firstIndex(of: "--tools")) + 1], "")
        XCTAssertEqual(args[try XCTUnwrap(args.firstIndex(of: "--system-prompt")) + 1], "Prompt do Quire")
        XCTAssertEqual(try recorded("config"), "/tmp/conta-pessoal")
        let stdin = try recorded("stdin")
        XCTAssertTrue(stdin.contains("Autora:\nOi"))
        XCTAssertTrue(stdin.hasSuffix("Melhore isto"))
    }

    func test_complete_whenNotLoggedIn_throwsAReadableError() async throws {
        let claude = try makeFakeClaude(stream: [#"{"type":"result","is_error":true,"result":"Not logged in · Please run /login"}"#])

        do {
            _ = try await ClaudeCodeProvider(executable: claude).complete(system: "s", messages: [AIMessage(role: .user, content: "x")])
            XCTFail("expected an error")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("/login"))
        }
    }

    func test_complete_whenExecutableMissing_saysWhere() async {
        let missing = directory.appendingPathComponent("nope")

        do {
            _ = try await ClaudeCodeProvider(executable: missing).complete(system: "s", messages: [])
            XCTFail("expected an error")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains(missing.path))
        }
    }

    func test_prompt_singleMessageIsSentAsIs() {
        XCTAssertEqual(ClaudeCodeProvider.prompt(from: [AIMessage(role: .user, content: "Só isto")]), "Só isto")
    }

    func test_factory_claudeCodeWhenSetUp_andAutomaticPrefersIt() throws {
        let claude = try makeFakeClaude(stream: [])
        struct Config: AIConfiguration {
            var engine: AIEngine
            var model = "m"
            var apiKey: String? = "k"
            var claudePath: String?
            var claudeConfigDirectory: String?
        }

        XCTAssertTrue(AIAdapterFactory(configuration: Config(engine: .claudeCode, claudePath: claude.path)).make() is ClaudeCodeProvider)
        XCTAssertTrue(AIAdapterFactory(configuration: Config(engine: .automatic, claudePath: claude.path)).make() is ClaudeCodeProvider)
        XCTAssertTrue(AIAdapterFactory(configuration: Config(engine: .automatic, claudePath: nil)).make() is OpenRouterProvider)
        XCTAssertTrue(AIAdapterFactory(configuration: Config(engine: .claudeCode, claudePath: "/nada/claude")).make() is DemoProvider)
    }
}
