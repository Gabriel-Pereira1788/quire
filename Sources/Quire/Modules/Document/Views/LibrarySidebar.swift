import QuireDesignTokens
import QuireDomain
import SwiftUI

struct LibrarySidebar: View {
    @EnvironmentObject private var model: AppCoordinator
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var results: [DocumentMeta] { model.store.filtered(by: query) }

    var body: some View {
        VStack(spacing: 0) {
            identity
            QSearchField(text: $query, focus: $searchFocused)
                .padding(.horizontal, Q.Space.l)
                .padding(.bottom, Q.Space.l)

            if model.store.documents.isEmpty {
                emptyLibrary
            } else if results.isEmpty {
                noResults
            } else {
                HStack { SectionLabel(query.isEmpty ? "Documents" : "\(results.count) result\(results.count == 1 ? "" : "s")"); Spacer() }
                    .padding(.horizontal, Q.Space.xl)
                    .padding(.bottom, Q.Space.s)
                List(selection: Binding(get: { model.store.selectedID },
                                        set: { id in model.store.flush(); model.store.selectedID = id })) {
                    ForEach(results) { doc in
                        DocumentRow(doc: doc, isRenaming: model.renamingID == doc.id)
                            .tag(doc.id)
                            .contextMenu {
                                Button("Renomear…") { model.renamingID = doc.id }
                                Divider()
                                Button("Mover para o Lixo…", role: .destructive) { model.requestDelete(doc.id) }
                            }
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .onDeleteCommand { model.requestDelete(nil) }
            }

            Hairline(color: Q.Color.borderSubtle)
            Button { model.newDocument() } label: {
                HStack(spacing: Q.Space.m) {
                    Image(systemName: "plus").font(.system(size: 12, weight: .medium))
                    Text("Novo documento")
                    Spacer()
                    ShortcutHint(keys: "⌘N")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(QButtonStyle(kind: .secondary))
            .padding(Q.Space.l)
        }
        .background(Q.Color.sidebar)
        .onChange(of: model.searchFocusRequest) { searchFocused = true }
    }

    private var identity: some View {
        HStack(spacing: Q.Space.m) {
            Text("Q")
                .font(.system(size: 15, weight: .semibold, design: .serif))
                .foregroundStyle(Q.Color.canvas)
                .frame(width: 20, height: 20)
                .background(Q.Color.textPrimary, in: RoundedRectangle(cornerRadius: 5))
                .accessibilityHidden(true)
            Text("Quire").font(.system(size: 13, weight: .semibold))
            Spacer()
        }
        .padding(.horizontal, Q.Space.xl)
        .padding(.top, Q.Space.xs)
        .padding(.bottom, Q.Space.l)
    }

    private var emptyLibrary: some View {
        VStack(spacing: Q.Space.s) {
            Text("Nenhum documento ainda").font(Q.Font.body).foregroundStyle(Q.Color.textSecondary)
            Text("Tudo o que você escreve fica neste Mac, em arquivos Markdown.")
                .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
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

struct DocumentRow: View {
    @EnvironmentObject private var model: AppCoordinator
    let doc: DocumentMeta
    let isRenaming: Bool
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Q.Space.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: Q.Space.m) {
                if isRenaming {
                    TextField("Título", text: $draft)
                        .textFieldStyle(.plain)
                        .font(Q.Font.bodyStrong)
                        .focused($fieldFocused)
                        .onSubmit(commit)
                        .onExitCommand { model.renamingID = nil }
                        .onAppear { draft = doc.title; fieldFocused = true }
                        .onChange(of: fieldFocused) { if !fieldFocused { commit() } }
                } else {
                    Text(doc.title).font(Q.Font.bodyStrong).foregroundStyle(Q.Color.textPrimary).lineLimit(1)
                }
                Spacer(minLength: Q.Space.s)
                Text(Self.relative(doc.modified)).font(.system(size: 11)).foregroundStyle(Q.Color.textTertiary)
            }
            Text(doc.snippet.isEmpty ? "Empty document" : doc.snippet)
                .font(Q.Font.caption)
                .foregroundStyle(Q.Color.textSecondary)
                .lineLimit(1)
        }
        .padding(.vertical, Q.Space.xs)
        .accessibilityElement(children: .combine)
    }

    private func commit() {
        guard model.renamingID == doc.id else { return }
        model.store.rename(doc.id, to: draft)
        model.renamingID = nil
    }

    static func relative(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return date.formatted(date: .omitted, time: .shortened) }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}
