import Foundation
import QuireDomain

/// Offline fallback: no network, no model. Honest about it — performs only a
/// mechanical, local cleanup for "Improve" and otherwise says plainly what it can't do.
public struct DemoProvider: AIProvider {
    private let latency: Duration

    /// `latency` lets the loading state be seen in the app; tests pass `.zero`.
    public init(latency: Duration = .milliseconds(450)) {
        self.latency = latency
    }

    public var isDemo: Bool { true }
    public var displayName: String { "Demo mode" }

    public func complete(system: String, messages: [AIMessage]) async throws -> String {
        try await Task.sleep(for: latency)
        let last = messages.last?.content ?? ""
        if last.contains("<task>improve</task>"), let passage = Prompts.extract("passage", from: last) {
            let cleaned = DemoProvider.mechanicalCleanup(passage)
            return """
            <revision>\(cleaned)</revision>
            <intent>improves</intent>
            <notes>
            - Demo mode: local cleanup only (spacing, filler words, capitalization). No AI model was used.
            </notes>
            """
        }
        if last.contains("<task>develop</task>") {
            return """
            **Demo mode — no AI model is connected**, so I can’t analyse this passage yet.

            When a provider is configured, *Develop idea* looks for the implicit step in your reasoning, \
            suggests where an example or counterpoint would strengthen it, and labels anything that would be a new idea rather than yours.

            Add an API key in **Settings (⌘,)** to enable it.
            """
        }
        let words = TextMetrics.wordCount(Prompts.extract("document", from: last) ?? "")
        return """
        **Demo mode — no AI model is connected.** I received your message and \
        the document context (\(words) words), but I can’t respond meaningfully without a provider.

        Add an OpenRouter API key in **Settings (⌘,)** to start a real conversation.
        """
    }

    public static func mechanicalCleanup(_ text: String) -> String {
        var cleaned = text
        for filler in ["actually ", "basically ", "really ", "just ", "very "] {
            cleaned = cleaned.replacingOccurrences(of: "\\b\(filler)", with: "", options: [.regularExpression, .caseInsensitive])
        }
        cleaned = cleaned.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
        cleaned = cleaned.replacingOccurrences(of: #"\s+([,.;:!?])"#, with: "$1", options: .regularExpression)
        // Capitalize sentence starts.
        var out = ""
        var capNext = true
        for ch in cleaned {
            if capNext, ch.isLetter { out.append(contentsOf: ch.uppercased()); capNext = false; continue }
            out.append(ch)
            if ".!?".contains(ch) { capNext = true } else if !ch.isWhitespace { capNext = false }
        }
        return out
    }
}
