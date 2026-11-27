import QuireDesignTokens
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppCoordinator
    @State private var columns: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            LibrarySidebar()
                .navigationSplitViewColumnWidth(min: Q.Size.sidebarMin, ideal: Q.Size.sidebarIdeal, max: Q.Size.sidebarMax)
        } detail: {
            Group {
                if let doc = model.current {
                    EditorView(doc: doc)
                        .id(doc.id)
                } else {
                    WelcomeView()
                }
            }
            .background(Q.Color.canvas)
        }
        .inspector(isPresented: $model.assistantVisible) {
            AssistantPanel()
                .inspectorColumnWidth(min: Q.Size.assistantMin, ideal: Q.Size.assistantIdeal, max: Q.Size.assistantMax)
        }
        .sheet(item: $model.reviewing) { proposal in
            CompareSheet(proposal: proposal)
                .environmentObject(model)
        }
        .alert("Mover para o Lixo?",
               isPresented: Binding(get: { model.pendingDeleteID != nil }, set: { if !$0 { model.pendingDeleteID = nil } }),
               presenting: model.pendingDeleteID.flatMap { id in model.store.documents.first { $0.id == id } }) { _ in
            Button("Mover para o Lixo", role: .destructive) { model.confirmDelete() }
            Button("Cancelar", role: .cancel) { model.pendingDeleteID = nil }
        } message: { doc in
            Text("“\(doc.title)” vai para o Lixo e pode ser restaurado pelo Finder. "
                     + "A conversa com o assistente é removida.")
        }
        .alert("Não foi possível aplicar a mudança",
               isPresented: Binding(get: { model.applyError != nil }, set: { if !$0 { model.applyError = nil } })) {
            Button("OK", role: .cancel) { model.applyError = nil }
        } message: {
            Text(model.applyError ?? "")
        }
        .alert("Não foi possível abrir sua biblioteca",
               isPresented: Binding(get: { model.store.loadError != nil }, set: { if !$0 { model.store.loadError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.store.loadError ?? "")
        }
        .tint(Q.Color.accent)
    }
}

/// First launch / nothing selected.
struct WelcomeView: View {
    @EnvironmentObject private var model: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: Q.Space.xxl - 2) {
            Text("Um lugar quieto para pensar por escrito.")
                .font(.system(size: 34, design: .serif))
                .foregroundStyle(Q.Color.textHeading)
            Text("Escreva livremente. Quando quiser uma segunda mente, selecione um trecho e peça — "
                     + "o assistente sugere, você decide.")
                .font(.system(size: 18, design: .serif))
                .lineSpacing(6)
                .foregroundStyle(Q.Color.textSecondary)
            Button { model.newDocument() } label: {
                HStack(spacing: Q.Space.m + 2) {
                    Text("Começar um documento")
                    Text("⌘N").font(Q.Font.mono).opacity(0.7)
                }
            }
            .buttonStyle(.qPrimary)
            Hairline(color: Q.Color.borderSubtle).padding(.top, Q.Space.l)
            Grid(alignment: .leading, horizontalSpacing: Q.Space.xxl, verticalSpacing: Q.Space.m + 2) {
                GridRow { hint("Melhorar a seleção", "⌘1"); hint("Desenvolver a seleção", "⌘2") }
                GridRow { hint("Discutir a seleção", "⌘3"); hint("Mostrar assistente", "⌥⌘0") }
            }
        }
        .frame(maxWidth: 420, alignment: .leading)
        .padding(Q.Space.page)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func hint(_ label: String, _ keys: String) -> some View {
        HStack {
            Text(label).font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
            Spacer(minLength: Q.Space.m)
            ShortcutHint(keys: keys)
        }
    }
}
