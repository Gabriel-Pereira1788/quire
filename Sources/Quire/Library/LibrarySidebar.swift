// The library: search and a quiet list (serif title, relative date). Arrow keys move the
// selection. Documents can live in a folder or at the root; folders show like an IDE's file
// navigator (chevron + glyph, collapsible) and accept drag-and-drop from any document row.

import QuireDesignTokens
import QuireDomain
import QuireSync
import SwiftUI

struct LibrarySidebar: View {
    @EnvironmentObject private var model: AppCoordinator
    @State private var query = ""
    @State private var collapsedFolders: Set<UUID> = []
    @State private var dropTargetFolderID: UUID?
    @State private var rootIsDropTarget = false
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    private var results: [DocumentMeta] { model.store.filtered(by: query) }

    /// Documents in visual order: each expanded folder's documents, then the ones with no
    /// folder — used for arrow-key navigation so it still makes sense once folders exist.
    private var visibleOrder: [DocumentMeta] {
        guard query.isEmpty else { return results }
        var order: [DocumentMeta] = []
        for folder in model.store.folders where !collapsedFolders.contains(folder.id) {
            order += model.store.documents.filter { $0.folderID == folder.id }
        }
        order += model.store.documents.filter { $0.folderID == nil }
        return order
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            QSearchField(text: $query, focus: $searchFocused)
                .padding(.horizontal, Q.Space.l)
                .padding(.bottom, Q.Space.l - 2)
            if model.store.documents.isEmpty {
                emptyLibrary
            } else if results.isEmpty {
                noResults
            } else {
                list
            }
            if let sync = model.sync, sync.enabled { syncFooter(sync) }
        }
        .background(Q.Color.sidebar)
        .onChange(of: model.searchFocusRequest) { searchFocused = true }
    }

    private func syncFooter(_ sync: SyncController) -> some View {
        Button { sync.syncNow() } label: {
            HStack(spacing: Q.Space.s) {
                Image(systemName: syncSymbol(sync.status))
                Text(sync.statusText).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .font(Q.Font.caption)
            .foregroundStyle(isFailure(sync.status) ? Q.Color.notice : Q.Color.textSecondary)
            .padding(.horizontal, Q.Space.l)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Hairline(color: Q.Color.border) }
        .help("Sincronizar agora")
        .accessibilityLabel("Sincronização: \(sync.statusText)")
    }

    private func syncSymbol(_ status: SyncEngine.Status) -> String {
        switch status {
        case .syncing: return "arrow.triangle.2.circlepath"
        case .failed: return "exclamationmark.icloud"
        case .off: return "icloud.slash"
        case .idle: return "checkmark.icloud"
        }
    }

    private func isFailure(_ status: SyncEngine.Status) -> Bool {
        if case .failed = status { return true }
        return false
    }

    private var header: some View {
        HStack {
            Spacer()
            QIconButton(systemImage: "folder.badge.plus", label: "Nova pasta") {
                model.newFolder()
            }
            QIconButton(systemImage: "sidebar.left", label: "Ocultar barra lateral", shortcutHint: "⌃⌘S") {
                model.toggleSidebar()
            }
        }
        .padding(.horizontal, Q.Space.l)
        .frame(height: WindowChrome.headerHeight)
    }

    private var list: some View {
        VStack(spacing: 0) {
            SectionLabel(heading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Q.Space.xxl - 4)
                .padding(.bottom, Q.Space.s)
            ScrollView {
                LazyVStack(spacing: 1) {
                    if query.isEmpty {
                        ForEach(model.store.folders) { folder in
                            folderSection(folder)
                        }
                        rootSection
                    } else {
                        ForEach(results) { doc in documentRow(doc) }
                    }
                }
                .padding(.horizontal, Q.Space.m)
            }
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .onMoveCommand(perform: move)
            .onDeleteCommand { model.requestDelete(nil) }
        }
    }

    private func folderSection(_ folder: Folder) -> some View {
        let isExpanded = !collapsedFolders.contains(folder.id)
        return VStack(spacing: 1) {
            FolderRow(folder: folder, isExpanded: isExpanded, isDropTarget: dropTargetFolderID == folder.id,
                     isRenaming: model.renamingFolderID == folder.id) {
                toggleCollapse(folder.id)
            }
            .contextMenu {
                Button("Renomear…") { model.renamingFolderID = folder.id }
                Divider()
                Button("Apagar pasta", role: .destructive) { model.store.deleteFolder(folder.id) }
            }
            .dropDestination(for: String.self) { items, _ in
                drop(items, into: folder.id)
            } isTargeted: { dropTargetFolderID = $0 ? folder.id : nil }
            if isExpanded {
                ForEach(model.store.documents.filter { $0.folderID == folder.id }) { doc in
                    documentRow(doc).padding(.leading, Q.Space.l)
                }
            }
        }
    }

    private var rootSection: some View {
        let rootDocuments = model.store.documents.filter { $0.folderID == nil }
        return VStack(spacing: 1) {
            ForEach(rootDocuments) { doc in documentRow(doc) }
        }
        .background(rootIsDropTarget ? Q.Color.accent.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 7))
        .dropDestination(for: String.self) { items, _ in
            drop(items, into: nil)
        } isTargeted: { rootIsDropTarget = $0 }
    }

    private func documentRow(_ doc: DocumentMeta) -> some View {
        DocumentRow(doc: doc, isSelected: model.store.selectedID == doc.id,
                   isRenaming: model.renamingID == doc.id) { select(doc.id) }
            .contextMenu {
                Button("Renomear…") { model.renamingID = doc.id }
                if !model.store.folders.isEmpty {
                    Menu("Mover para") {
                        if doc.folderID != nil {
                            Button("Sem pasta") { model.store.move(doc.id, to: nil) }
                        }
                        ForEach(model.store.folders.filter { $0.id != doc.folderID }) { folder in
                            Button(folder.name) { model.store.move(doc.id, to: folder.id) }
                        }
                    }
                }
                Divider()
                Button("Mover para o Lixo…", role: .destructive) { model.requestDelete(doc.id) }
            }
            .draggable(doc.id.uuidString)
    }

    private func drop(_ items: [String], into folderID: UUID?) -> Bool {
        for item in items {
            guard let id = UUID(uuidString: item) else { continue }
            model.store.move(id, to: folderID)
        }
        return true
    }

    private func toggleCollapse(_ id: UUID) {
        if collapsedFolders.contains(id) { collapsedFolders.remove(id) } else { collapsedFolders.insert(id) }
    }

    private var heading: String {
        guard !query.isEmpty else { return "Documentos" }
        return "\(results.count) \(results.count == 1 ? "resultado" : "resultados")"
    }

    private func select(_ id: UUID) {
        model.store.flush()
        model.store.selectedID = id
        listFocused = true
    }

    private func move(_ direction: MoveCommandDirection) {
        guard let current = visibleOrder.firstIndex(where: { $0.id == model.store.selectedID }) else { return }
        switch direction {
        case .up where current > 0: select(visibleOrder[current - 1].id)
        case .down where current < visibleOrder.count - 1: select(visibleOrder[current + 1].id)
        default: break
        }
    }

    private var emptyLibrary: some View {
        VStack(spacing: Q.Space.s) {
            Text("Nenhum documento ainda").font(Q.Font.body).foregroundStyle(Q.Color.textSecondary)
            Text("Tudo o que você escreve fica neste Mac, em arquivos Markdown.")
                .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 28)
        .frame(maxHeight: .infinity)
    }

    private var noResults: some View {
        VStack(spacing: Q.Space.s) {
            Text("Nenhum resultado para “\(query)”").font(Q.Font.body).foregroundStyle(Q.Color.textSecondary)
            Button("Limpar busca") { query = "" }.buttonStyle(.qGhost)
        }
        .frame(maxHeight: .infinity)
    }
}
