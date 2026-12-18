import SwiftUI
import Combine
import QuireAssistant
import QuireDesignTokens
import QuireDocuments
import QuireDomain
import QuirePersistence
import QuireSettings
import QuireSync

/// Orchestrates the modules and the cross-module workflow:
/// selection → AI action → proposal → review → apply (undoable).
/// This is the only type allowed to know about more than one module —
/// modules themselves never import each other's views or view models.
@MainActor
final class AppCoordinator: ObservableObject {
    let store: DocumentListViewModel
    let assistant: AssistantViewModel
    let editor = EditorViewModel()
    /// `nil` when documents don't live in a real folder (tests, previews).
    let sync: SyncController?
    /// Answers the iPhone's assistant with this Mac's Claude Code. `nil` with `sync`.
    let relay: MacRelay?

    @Published var assistantVisible: Bool = UserDefaults.standard.object(forKey: "ui.assistantVisible") as? Bool ?? true {
        didSet { UserDefaults.standard.set(assistantVisible, forKey: "ui.assistantVisible") }
    }
    @Published var sidebarVisible: Bool = UserDefaults.standard.object(forKey: "ui.sidebarVisible") as? Bool ?? true {
        didSet { UserDefaults.standard.set(sidebarVisible, forKey: "ui.sidebarVisible") }
    }
    @Published private(set) var assistantWidth: CGFloat = AppCoordinator.storedAssistantWidth
    @Published var selection: EditorSelection = .none
    @Published var reviewing: Proposal?
    @Published var applyError: String?
    @Published var renamingID: UUID?
    @Published var renamingFolderID: UUID?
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
        if let repository = documents as? DocumentRepository {
            sync = SyncController(library: store, directory: repository.directory, deviceName: "Mac")
            relay = MacRelay(settings: settings)
        } else {
            sync = nil
            relay = nil
        }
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
        if let sync {
            sync.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &bag)
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
                .sink { [weak sync] _ in sync?.appBecameActive() }
                .store(in: &bag)
            sync.apply()
        }
        if let relay {
            // One plan, one ring: what the iPhone spends shows here, and the reverse.
            relay.onUsage = { [weak assistant] in assistant?.record(usage: $0) }
            assistant.$usage.sink { [weak relay] in relay?.report($0) }.store(in: &bag)
            relay.apply()
        }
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

    func newFolder() {
        let folder = store.createFolder(name: "Nova pasta")
        renamingFolderID = folder.id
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

    private static var storedAssistantWidth: CGFloat {
        let stored = UserDefaults.standard.object(forKey: "ui.assistantWidth") as? Double
        return min(max(stored.map { CGFloat($0) } ?? Q.Size.assistantIdeal, Q.Size.assistantMin), Q.Size.assistantMax)
    }

    var assistantExpanded: Bool { assistantWidth >= Q.Size.assistantWide }

    func setAssistantWidth(_ width: CGFloat) {
        assistantWidth = min(max(width, Q.Size.assistantMin), Q.Size.assistantMax)
        UserDefaults.standard.set(Double(assistantWidth), forKey: "ui.assistantWidth")
    }

    func toggleAssistantExpanded() {
        withAnimation(Q.Motion.panel) {
            setAssistantWidth(assistantExpanded ? Q.Size.assistantIdeal : Q.Size.assistantWide)
        }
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
