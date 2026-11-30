// Small text pieces and the search field shared by the sidebar.

import QuireDesignTokens
import SwiftUI

struct ShortcutHint: View {
    let keys: String

    var body: some View {
        Text(keys).font(.system(size: 11)).foregroundStyle(Q.Color.textTertiary)
    }
}

struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(Q.Font.label).tracking(0.2).foregroundStyle(Q.Color.textSecondary)
    }
}

struct QSearchField: View {
    @Binding var text: String
    var placeholder = "Buscar"
    var shortcut: String? = "⇧⌘F"
    var focus: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: Q.Space.s) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Q.Color.textSecondary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(Q.Font.body)
                .foregroundStyle(Q.Color.textPrimary)
                .focused(focus)
                .accessibilityLabel("Buscar documentos")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Q.Color.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Limpar busca")
            } else if let shortcut {
                ShortcutHint(keys: shortcut)
            }
        }
        .padding(.horizontal, Q.Space.m)
        .frame(height: Q.Size.control)
        .background(Q.Color.searchFill, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(focus.wrappedValue ? Q.Color.accent : .clear))
    }
}
