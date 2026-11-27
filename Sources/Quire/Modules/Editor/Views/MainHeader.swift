// The 52 pt header of the writing column: the document's title and save state on the left,
// new, share and the assistant on the right. Its own row, not the window toolbar.

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct MainHeader: View {
    @EnvironmentObject private var model: AppCoordinator
    let doc: DocumentMeta?
    @State private var title = ""
    @FocusState private var titleFocused: Bool

    var body: some View {
        HStack(spacing: Q.Space.s) {
            if !model.sidebarVisible {
                Spacer().frame(width: 64)
                QIconButton(systemImage: "sidebar.left", label: "Mostrar barra lateral", shortcutHint: "⌃⌘S") {
                    model.toggleSidebar()
                }
            }
            if let doc { documentInfo(doc) }
            Spacer(minLength: Q.Space.l)
            if let doc { actions(doc) }
            AssistantToggle(isOn: model.assistantVisible) { model.toggleAssistant() }
        }
        .padding(.leading, model.sidebarVisible ? Q.Space.xxl - 4 : Q.Space.l)
        .padding(.trailing, Q.Space.l)
        .frame(height: WindowChrome.headerHeight)
        .overlay(alignment: .bottom) { Hairline(color: Q.Color.border) }
        .onAppear(perform: prepareTitle)
        .onChange(of: model.titleFocusRequest) { titleFocused = true }
        .onChange(of: doc?.title) { if !titleFocused { title = doc?.title ?? "" } }
    }

    private func documentInfo(_ doc: DocumentMeta) -> some View {
        HStack(spacing: Q.Space.l) {
            TextField("Sem título", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Q.Color.textPrimary)
                .focused($titleFocused)
                .frame(minWidth: 80, maxWidth: 320)
                .fixedSize()
                .onSubmit { model.store.rename(doc.id, to: title); model.editor.focus() }
                .onChange(of: titleFocused) { if !titleFocused { model.store.rename(doc.id, to: title) } }
                .accessibilityLabel("Título do documento")
            SaveStatusView(state: model.store.saveState) { model.store.flush(doc.id) }
        }
    }

    private func actions(_ doc: DocumentMeta) -> some View {
        HStack(spacing: 2) {
            QIconButton(systemImage: "square.and.pencil", label: "Novo documento", shortcutHint: "⌘N") {
                model.newDocument()
            }
            ShareLink(item: model.store.body(for: doc.id)) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 14))
                    .frame(width: Q.Size.control, height: Q.Size.control)
                    .foregroundStyle(Q.Color.textSecondary)
            }
            .buttonStyle(.plain)
            .help("Compartilhar")
        }
    }

    private func prepareTitle() {
        guard let doc else { return }
        title = doc.title == "Sem título" ? "" : doc.title
        if title.isEmpty && model.store.body(for: doc.id).isEmpty { titleFocused = true }
    }
}

struct AssistantToggle: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Assistente", systemImage: "text.bubble")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Q.Color.pencil)
                .padding(.horizontal, Q.Space.m + 2)
                .frame(height: Q.Size.control)
                .background(isOn ? Q.Color.userBubble : .clear, in: RoundedRectangle(cornerRadius: Q.Radius.md))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .help(isOn ? "Ocultar assistente (⌥⌘0)" : "Mostrar assistente (⌥⌘0)")
    }
}
