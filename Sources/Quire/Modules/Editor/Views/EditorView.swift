// The writing window: the document title and save state in the toolbar, the text in a calm column,
// and the word count tucked into a corner.

import QuireAssistant
import QuireDesignTokens
import QuireDomain
import SwiftUI

struct EditorView: View {
    @EnvironmentObject private var model: AppCoordinator
    let doc: DocumentMeta
    @State private var title = ""
    @FocusState private var titleFocused: Bool

    var body: some View {
        let text = model.bodyBinding(for: doc.id)
        ZStack(alignment: .topLeading) {
            MarkdownTextView(text: text,
                             documentID: doc.id,
                             selection: $model.selection,
                             controller: model.editor,
                             onAction: { model.perform($0) })
            if !model.selection.isEmpty {
                SelectionActionBar(anchor: model.selection.anchor)
                    .transition(.opacity)
            }
        }
        .animation(Q.Motion.quick, value: model.selection.isEmpty)
        .background(Q.Color.canvas)
        .overlay(alignment: .bottomTrailing) { counter(text.wrappedValue) }
        .toolbar { toolbar(text: text.wrappedValue) }
        .navigationTitle("")
        .onAppear {
            title = doc.title == "Sem título" ? "" : doc.title
            if text.wrappedValue.isEmpty && title.isEmpty { titleFocused = true }
        }
        .onChange(of: model.titleFocusRequest) { titleFocused = true }
        .onChange(of: doc.title) { if !titleFocused { title = doc.title } }
    }

    private func counter(_ text: String) -> some View {
        let words = TextMetrics.wordCount(text)
        let selected = TextMetrics.wordCount(model.selection.text)
        var label = "\(words) \(words == 1 ? "palavra" : "palavras")"
        if selected > 0 { label += " · \(selected) \(selected == 1 ? "selecionada" : "selecionadas")" }
        return Text(label)
            .font(Q.Font.caption)
            .foregroundStyle(Q.Color.textSecondary)
            .padding(.trailing, Q.Space.xxl - 4)
            .padding(.bottom, Q.Space.l + 2)
            .allowsHitTesting(false)
    }

    @ToolbarContentBuilder
    private func toolbar(text: String) -> some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            HStack(spacing: Q.Space.l) {
                TextField("Sem título", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Q.Color.textPrimary)
                    .focused($titleFocused)
                    .frame(minWidth: 120, maxWidth: 320)
                    .fixedSize()
                    .onSubmit { model.store.rename(doc.id, to: title); model.editor.focus() }
                    .onChange(of: titleFocused) { if !titleFocused { model.store.rename(doc.id, to: title) } }
                    .accessibilityLabel("Título do documento")
                SaveStatusView(state: model.store.saveState) { model.store.flush(doc.id) }
            }
        }
        .sharedBackgroundVisibility(.hidden)
        ToolbarItemGroup(placement: .primaryAction) {
            Button { model.newDocument() } label: { Image(systemName: "square.and.pencil") }
                .help("Novo documento (⌘N)")
            ShareLink(item: text) { Image(systemName: "square.and.arrow.up") }
                .help("Compartilhar")
            AssistantToggle(isOn: model.assistantVisible) { model.toggleAssistant() }
        }
    }
}

private struct AssistantToggle: View {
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
