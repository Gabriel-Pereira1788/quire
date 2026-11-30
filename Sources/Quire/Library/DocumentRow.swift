// One library row: the author's title in serif and when it was last touched.

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct DocumentRow: View {
    @EnvironmentObject private var model: AppCoordinator
    let doc: DocumentMeta
    let isSelected: Bool
    let isRenaming: Bool
    let onSelect: () -> Void
    @State private var draft = ""
    @State private var hovering = false
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
            Text(RelativeDateText.string(for: doc.modified))
                .font(Q.Font.caption)
                .foregroundStyle(Q.Color.textSecondary)
        }
        .padding(.horizontal, Q.Space.l)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: 7))
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var background: Color {
        if isSelected { return Q.Color.rowSelected }
        return hovering ? Q.Color.rowSelected.opacity(0.5) : .clear
    }

    @ViewBuilder private var title: some View {
        if isRenaming {
            TextField("Título", text: $draft)
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .medium, design: .serif))
                .focused($fieldFocused)
                .onSubmit(commit)
                .onExitCommand { model.renamingID = nil }
                .onAppear { draft = doc.title; fieldFocused = true }
                .onChange(of: fieldFocused) { if !fieldFocused { commit() } }
        } else {
            Text(doc.title)
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(Q.Color.textPrimary)
                .lineLimit(1)
        }
    }

    private func commit() {
        guard model.renamingID == doc.id else { return }
        model.store.rename(doc.id, to: draft)
        model.renamingID = nil
    }
}
