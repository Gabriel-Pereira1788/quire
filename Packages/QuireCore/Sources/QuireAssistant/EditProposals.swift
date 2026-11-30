// Turns an assistant reply into either plain chat or a proposal to write into the document.

import Foundation
import QuireAI
import QuireDomain

extension AssistantViewModel {
    func appendReply(_ reply: String, body: String) {
        guard let edit = EditRequest.parse(reply),
              let proposal = Self.proposal(for: edit, in: body, isDemo: provider.isDemo) else {
            append(ChatMessage(id: UUID(), role: .assistant, text: reply, isDemo: provider.isDemo))
            return
        }
        let text = edit.message.isEmpty ? "Escrevi um trecho para o documento. Veja a mudança e decida." : edit.message
        append(ChatMessage(id: UUID(), role: .assistant, text: text, proposal: proposal, isDemo: provider.isDemo))
    }

    static func proposal(for edit: EditRequest.Edit, in body: String, isDemo: Bool) -> Proposal? {
        let text = body as NSString
        var range = NSRange(location: NSNotFound, length: 0)
        if edit.find.isEmpty {
            range = Self.lastParagraph(of: text)
        } else {
            range = text.range(of: edit.find)
        }
        guard range.location != NSNotFound else { return nil }
        var revised = edit.replace
        if edit.find.isEmpty && range.length > 0 { revised = text.substring(with: range) + "\n\n" + edit.replace }
        let original = text.substring(with: range)
        let addsOnly = revised.hasPrefix(original) && !original.isEmpty
        return Proposal(id: UUID(), action: "edit", location: range.location, length: range.length,
                        original: original, revised: revised, notes: [],
                        intentRaw: addsOnly || original.isEmpty ? "newIdea" : "improves",
                        status: .pending, isDemo: isDemo)
    }

    private static func lastParagraph(of text: NSString) -> NSRange {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines) as NSString
        guard trimmed.length > 0 else { return NSRange(location: 0, length: 0) }
        let end = text.range(of: trimmed as String, options: .backwards)
        let start = trimmed.range(of: "\n\n", options: .backwards)
        let offset = start.location == NSNotFound ? 0 : NSMaxRange(start)
        return NSRange(location: end.location + offset, length: trimmed.length - offset)
    }
}
