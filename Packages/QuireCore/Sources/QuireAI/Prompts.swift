import Foundation
import QuireDomain

/// Prompt construction and response parsing. Kept separate from the
/// adapters so the "help users think without thinking for them" rules
/// live in one auditable place.
public enum Prompts {

    public static let system = """
    You are the thinking companion inside Quire, a private writing app. The author's ideas and voice come first.

    Rules:
    - Help the author think better; never think for them. Prefer questions, observations and options over rewrites.
    - Preserve the author's intent and voice. When you suggest wording, stay as close to their words as possible.
    - Always distinguish improving an existing idea from introducing a new one. If you introduce a new idea, say so explicitly.
    - Point out unclear arguments, missing connections, contradictions and unsupported leaps, concretely and briefly.
    - Offer analogies, counterpoints and alternative perspectives when useful, labelled as such.
    - Reply in the language the author writes in.
    - Be concise. Use short paragraphs; Markdown is fine.

    Writing into the document:
    - You may write text for the document when the author asks for it (a poem, a paragraph, an example), or when a
      concrete example would clearly help. Otherwise keep to the rules above.
    - Never claim to have changed the document. Propose the change in a single edit block; the author sees it as a
      diff and accepts or discards it.
    - Edit block format, and nothing else inside it:
      <edit>
      <find>text that already exists in the document, copied exactly; leave empty to add at the end</find>
      <replace>what that text becomes. To add after it, repeat the found text and then the new text</replace>
      </edit>
    - Write one or two short sentences outside the block saying what you propose and why.
    """

    public static func documentContext(title: String, body: String, limit: Int = 24_000) -> String {
        let trimmed = body.count > limit ? String(body.prefix(limit)) + "\n[…truncated]" : body
        return "<document title=\"\(title)\">\n\(trimmed)\n</document>"
    }

    public static func chat(question: String, quote: String?, title: String, body: String) -> String {
        var prompt = documentContext(title: title, body: body)
        if let quote { prompt += "\n<selected_passage>\n\(quote)\n</selected_passage>" }
        prompt += "\n\n\(question)"
        return prompt
    }

    public static func improve(passage: String, title: String, body: String) -> String {
        """
        <task>improve</task>
        \(documentContext(title: title, body: body))
        <passage>\(passage)</passage>

        Improve only the passage: fix grammar, improve clarity and flow, remove unnecessary repetition.
        Do NOT change its meaning, add claims, or change the author's voice. Keep Markdown syntax intact.
        Reply in exactly this format and nothing else:
        <revision>the improved passage</revision>
        <intent>improves | reorders</intent>
        <notes>
        - one short line per change, in plain language
        </notes>
        """
    }

    public static func develop(passage: String, title: String, body: String) -> String {
        """
        <task>develop</task>
        \(documentContext(title: title, body: body))
        <passage>\(passage)</passage>

        Help the author develop this idea. Do not rewrite the passage. Instead:
        1. Name the implicit step or connection that would make the reasoning clearer.
        2. Suggest one or two ways to expand or structure it (an example, a counterpoint, an analogy).
        3. Ask one question that would help the author decide.
        Label any suggestion that introduces a new idea with "New idea:".
        """
    }

    // MARK: Parsing

    public static func extract(_ tag: String, from text: String) -> String? {
        guard let open = text.range(of: "<\(tag)"),
              let openEnd = text.range(of: ">", range: open.upperBound..<text.endIndex),
              let close = text.range(of: "</\(tag)>", range: openEnd.upperBound..<text.endIndex) else { return nil }
        return String(text[openEnd.upperBound..<close.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether a parsed revision improves the passage in place or reorders it.
    /// Deliberately decoupled from `IntentKind` (Assistant module's presentation enum):
    /// prompt parsing shouldn't depend on how a module chooses to display intent.
    public enum RevisionIntent: Sendable { case improves, reorders }
    public struct Revision: Sendable {
        public var text: String
        public var intent: RevisionIntent
        public var notes: [String]
    }

    public static func parseRevision(_ response: String) -> Revision? {
        guard let text = extract("revision", from: response), !text.isEmpty else { return nil }
        let intentRaw = extract("intent", from: response)?.lowercased() ?? ""
        let notes = (extract("notes", from: response) ?? "")
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "-• ").union(.whitespaces)) }
            .filter { !$0.isEmpty }
        return Revision(text: text, intent: intentRaw.contains("reorder") ? .reorders : .improves, notes: notes)
    }
}
