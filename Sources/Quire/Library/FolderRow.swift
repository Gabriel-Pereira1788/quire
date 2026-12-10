// One folder header: name, a disclosure chevron and a folder glyph like an IDE's file
// navigator. Expand/collapse is local to the sidebar session, not persisted.

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct FolderRow: View {
    @EnvironmentObject private var model: AppCoordinator
    let folder: Folder
    let isExpanded: Bool
    let isDropTarget: Bool
    let isRenaming: Bool
    let onToggle: () -> Void
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Q.Color.textSecondary)
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                .frame(width: 12)
            Image(systemName: "folder.fill")
                .font(.system(size: 13))
                .foregroundStyle(Q.Color.accent)
            name
            Spacer()
        }
        .padding(.horizontal, Q.Space.l)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .background(isDropTarget ? Q.Color.accent.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 7))
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
    }

    @ViewBuilder private var name: some View {
        if isRenaming {
            TextField("Nome da pasta", text: $draft)
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .focused($fieldFocused)
                .onSubmit(commit)
                .onExitCommand { model.renamingFolderID = nil }
                .onAppear { draft = folder.name; fieldFocused = true }
                .onChange(of: fieldFocused) { if !fieldFocused { commit() } }
        } else {
            Text(folder.name)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Q.Color.textPrimary)
                .lineLimit(1)
        }
    }

    private func commit() {
        guard model.renamingFolderID == folder.id else { return }
        model.store.renameFolder(folder.id, to: draft)
        model.renamingFolderID = nil
    }
}
