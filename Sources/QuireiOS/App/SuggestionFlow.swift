// Runs a selection action across the editor, library and assistant. Plain logic, no UIKit.

import Foundation
import QuireAssistant
import QuireDocuments
import QuireDomain

@MainActor
protocol TextEditing: AnyObject {
    func replace(original: String, at range: NSRange, with replacement: String) -> Bool
}

@MainActor
final class SuggestionFlow {
    weak var editor: TextEditing?
    var onReview: (Proposal) -> Void = { _ in }
    var onAssistantNeeded: () -> Void = {}
    var onApplyFailed: () -> Void = {}

    private let library: DocumentListViewModel
    private let assistant: AssistantViewModel
    private var reviewOnResolve = false

    init(library: DocumentListViewModel, assistant: AssistantViewModel) {
        self.library = library
        self.assistant = assistant
    }

    func perform(_ action: SelectionAction, passage: String, range: NSRange) {
        guard let doc = library.selected, !passage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !assistant.isWorking else { return }
        let body = library.body(for: doc.id)
        onAssistantNeeded()
        switch action {
        case .improve:
            assistant.improve(passage: passage, range: range, title: doc.title, body: body)
        case .compare:
            reviewOnResolve = true
            assistant.improve(passage: passage, range: range, title: doc.title, body: body) { [weak self] proposal in
                guard let self, self.reviewOnResolve else { return }
                self.reviewOnResolve = false
                self.onReview(proposal)
            }
        case .develop:
            assistant.develop(passage: passage, title: doc.title, body: body)
        case .discuss:
            assistant.discuss(passage: passage)
        }
    }

    func sendDraft() {
        guard let doc = library.selected else { return }
        assistant.send(title: doc.title, body: library.body(for: doc.id))
    }

    func apply(_ proposal: Proposal, revised: String) -> Bool {
        let applied = editor?.replace(original: proposal.original, at: proposal.range, with: revised) ?? false
        if applied {
            assistant.setStatus(.applied, for: proposal.id, revised: revised)
        } else {
            onApplyFailed()
        }
        return applied
    }

    func discard(_ proposal: Proposal) {
        assistant.setStatus(.discarded, for: proposal.id)
    }
}
