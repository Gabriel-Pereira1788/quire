// The library: search and a quiet list (serif title, relative date). Arrow keys move the selection.

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct LibrarySidebar: View {
    @EnvironmentObject private var model: AppCoordinator
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    private var results: [DocumentMeta] { model.store.filtered(by: query) }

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
        }
        .background(Q.Color.sidebar)
        .onChange(of: model.searchFocusRequest) { searchFocused = true }
    }

    private var header: some View {
        HStack {
            Spacer()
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
                    ForEach(results) { doc in
                        DocumentRow(doc: doc, isSelected: model.store.selectedID == doc.id,
                                    isRenaming: model.renamingID == doc.id) { select(doc.id) }
                            .contextMenu {
                                Button("Renomear…") { model.renamingID = doc.id }
                                Divider()
                                Button("Mover para o Lixo…", role: .destructive) { model.requestDelete(doc.id) }
                            }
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
        guard let current = results.firstIndex(where: { $0.id == model.store.selectedID }) else { return }
        switch direction {
        case .up where current > 0: select(results[current - 1].id)
        case .down where current < results.count - 1: select(results[current + 1].id)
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
