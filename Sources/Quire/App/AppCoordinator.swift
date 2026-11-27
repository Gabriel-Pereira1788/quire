import SwiftUI
import Combine
import QuireAssistant
import QuireDesignTokens
import QuireDocuments
import QuireDomain
import QuirePersistence
import QuireSettings

/// Orchestrates the modules and the cross-module workflow:
/// selection → AI action → proposal → review → apply (undoable).
/// This is the only type allowed to know about more than one module —
/// modules themselves never import each other's views or view models.
@MainActor
final class AppCoordinator: ObservableObject {
    let store: DocumentListViewModel
    let assistant: AssistantViewModel
    let editor = EditorViewModel()

    @Published var assistantVisible: Bool = UserDefaults.standard.object(forKey: "ui.assistantVisible") as? Bool ?? true {
        didSet { UserDefaults.standard.set(assistantVisible, forKey: "ui.assistantVisible") }
    }
    @Published var sidebarVisible: Bool = UserDefaults.standard.object(forKey: "ui.sidebarVisible") as? Bool ?? true {
        didSet { UserDefaults.standard.set(sidebarVisible, forKey: "ui.sidebarVisible") }
    }
    @Published var selection: EditorSelection = .none
    @Published var reviewing: Proposal?
    @Published var applyError: String?
    @Published var renamingID: UUID?
    @Published var pendingDeleteID: UUID?
    @Published var searchFocusRequest = 0
    @Published var composerFocusRequest = 0
    @Published var titleFocusRequest = 0
    /// Opens the review sheet as soon as the next improvement resolves ("Compare changes").
    private var reviewOnResolve = false

    private var bag = Set<AnyCancellable>()

    init(documents: any DocumentStoring = DocumentRepository(),
         conversations: any ConversationStoring = ConversationRepository(),
         settings: any AISettingsStoring = SystemAISettings()) {
        store = DocumentListViewModel(documents: documents)
        assistant = AssistantViewModel(configuration: settings, conversations: conversations)
        // Forward nested module changes so views observing the coordinator refresh.
        store.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &bag)
        assistant.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &bag)
        store.$selectedID
            .removeDuplicates()
            .sink { [weak self] id in
                guard let self else { return }
                self.selection = .none
                self.assistant.bind(to: id)
            }
            .store(in: &bag)
    }

    var current: DocumentMeta? { store.selected }

    func bodyBinding(for id: UUID) -> Binding<String> {
        Binding(get: { [unowned self] in self.store.body(for: id) },
                set: { [unowned self] in self.store.updateBody(id, $0) })
    }

    // MARK: Documents

    func newDocument() {
        store.flush()
        store.create()
        titleFocusRequest += 1
    }

    func requestDelete(_ id: UUID?) { pendingDeleteID = id ?? store.selectedID }

    func confirmDelete() {
        guard let id = pendingDeleteID else { return }
        store.delete(id)
        pendingDeleteID = nil
    }

    // MARK: Assistant

    func toggleSidebar() {
        withAnimation(Q.Motion.panel) { sidebarVisible.toggle() }
    }

    func toggleAssistant() {
        withAnimation(Q.Motion.panel) { assistantVisible.toggle() }
    }

    var canRunSelectionAction: Bool { current != nil && !selection.isEmpty && !assistant.isWorking }

    func perform(_ action: SelectionAction) {
        guard let doc = current, !selection.isEmpty else { return }
        let body = store.body(for: doc.id)
        let passage = selection.text
        let range = selection.range
        if !assistantVisible { withAnimation(Q.Motion.panel) { assistantVisible = true } }

        switch action {
        case .improve:
            assistant.improve(passage: passage, range: range, title: doc.title, body: body)
        case .compare:
            reviewOnResolve = true
            assistant.improve(passage: passage, range: range, title: doc.title, body: body) { [weak self] proposal in
                guard let self, self.reviewOnResolve else { return }
                self.reviewOnResolve = false
                self.reviewing = proposal
            }
        case .develop:
            assistant.develop(passage: passage, title: doc.title, body: body)
        case .discuss:
            assistant.discuss(passage: passage)
            composerFocusRequest += 1
        }
    }

    func sendDraft() {
        guard let doc = current else { return }
        assistant.send(title: doc.title, body: store.body(for: doc.id))
    }

    // MARK: Review & apply

    func review(_ proposal: Proposal) { reviewing = proposal }

    func apply(_ proposal: Proposal, revised: String) {
        let ok = editor.replace(original: proposal.original, at: proposal.range, with: revised,
                                actionName: "Apply Suggestion")
        if ok {
            assistant.setStatus(.applied, for: proposal.id, revised: revised)
            reviewing = nil
        } else {
            applyError = "The original passage has changed since this suggestion was made, so it wasn’t applied. Your text is untouched."
        }
    }

    func discard(_ proposal: Proposal) {
        assistant.setStatus(.discarded, for: proposal.id)
        reviewing = nil
        editor.focus()
    }
}
