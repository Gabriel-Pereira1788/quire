// The assistant asks to write into the document with an <edit> block; the author sees a diff and decides.

import Foundation

public enum EditRequest {
    public struct Edit: Equatable, Sendable {
        /// Existing text the edit anchors to; empty means "add at the end of the document".
        public var find: String
        public var replace: String
        /// What the assistant said around the block.
        public var message: String
    }

    public static func parse(_ reply: String) -> Edit? {
        guard let block = Prompts.extract("edit", from: reply),
              let replace = Prompts.extract("replace", from: block),
              !replace.isEmpty else { return nil }
        let find = Prompts.extract("find", from: block) ?? ""
        let message = reply.replacingOccurrences(of: #"<edit>[\s\S]*?</edit>"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Edit(find: find, replace: replace, message: message)
    }
}
