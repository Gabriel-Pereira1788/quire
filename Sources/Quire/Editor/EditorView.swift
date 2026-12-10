// The writing surface: the text in a calm column, the selection actions above the chosen passage,
// and the word count tucked into a corner.

import QuireAssistant
import QuireDesignTokens
import QuireDomain
import SwiftUI

struct EditorView: View {
    @EnvironmentObject private var model: AppCoordinator
    let doc: DocumentMeta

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
    }

    private func counter(_ text: String) -> some View {
        let words = TextMetrics.wordCount(text)
        let characters = TextMetrics.characterCount(text)
        let selected = TextMetrics.wordCount(model.selection.text)
        var label = "\(words) \(words == 1 ? "palavra" : "palavras") · "
            + "\(characters) \(characters == 1 ? "caractere" : "caracteres")"
        if selected > 0 { label += " · \(selected) \(selected == 1 ? "selecionada" : "selecionadas")" }
        return Text(label)
            .font(Q.Font.caption)
            .foregroundStyle(Q.Color.textSecondary)
            .padding(.trailing, Q.Space.xxl - 4)
            .padding(.bottom, Q.Space.l + 2)
            .allowsHitTesting(false)
    }
}
