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
        VStack(spacing: 0) {
            // Title — in the centered column, above the Markdown body.
            TextField("Sem título", text: $title, axis: .vertical)
                .textFieldStyle(.plain)
                .font(Q.Font.proseTitle)
                .foregroundStyle(Q.Color.textHeading)
                .focused($titleFocused)
                .onSubmit { model.store.rename(doc.id, to: title); model.editor.focus() }
                .onChange(of: titleFocused) { if !titleFocused { model.store.rename(doc.id, to: title) } }
                .frame(maxWidth: Q.Size.measure - 2 * Q.Space.page, alignment: .leading)
                .padding(.top, Q.Space.pageTop)
                .padding(.horizontal, Q.Space.page)
                .accessibilityLabel("Título do documento")

            ZStack(alignment: .topLeading) {
                MarkdownTextView(text: text,
                                 documentID: doc.id,
                                 selection: $model.selection,
                                 controller: model.editor,
                                 onAction: { model.perform($0) })

                if !model.selection.isEmpty {
                    SelectionActionBar(anchor: model.selection.anchor)
                        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .topLeading)))
                }
            }
            .animation(Q.Motion.quick, value: model.selection.isEmpty)
        }
        .background(Q.Color.canvas)
        .overlay(alignment: .bottom) { statusLine(text.wrappedValue) }
        .toolbar { toolbar }
        .navigationTitle(doc.title)
        .onAppear {
            title = doc.title == "Sem título" ? "" : doc.title
            if text.wrappedValue.isEmpty && title.isEmpty { titleFocused = true }
        }
        .onChange(of: model.titleFocusRequest) { titleFocused = true }
        .onChange(of: doc.title) { if !titleFocused { title = doc.title } }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            HStack(spacing: Q.Space.l) {
                Text(doc.title).font(Q.Font.bodyStrong).foregroundStyle(Q.Color.textPrimary).lineLimit(1)
                SaveStatusView(state: model.store.saveState) { model.store.flush(doc.id) }
            }
        }
        if !model.assistantVisible {
            ToolbarItem(placement: .primaryAction) {
                Button { model.toggleAssistant() } label: {
                    Label("Mostrar assistente", systemImage: "sidebar.right")
                }
                .help("Mostrar assistente (⌥⌘0)")
            }
        }
    }

    private func statusLine(_ text: String) -> some View {
        HStack(spacing: Q.Space.xl) {
            Text("Markdown")
            Text("·").accessibilityHidden(true)
            Text("\(TextMetrics.wordCount(text)) palavras")
        }
        .font(.system(size: 11))
        .foregroundStyle(Q.Color.textTertiary)
        .frame(maxWidth: .infinity)
        .frame(height: 28)
        .background(Q.Color.canvas)
        .overlay(alignment: .top) { Hairline(color: Q.Color.borderSubtle) }
    }
}

struct SaveStatusView: View {
    let state: SaveState
    var retry: () -> Void

    var body: some View {
        switch state {
        case .saved:
            Label("Salvo", systemImage: "checkmark")
                .labelStyle(StatusLabelStyle()).foregroundStyle(Q.Color.textTertiary)
        case .saving:
            Label("Salvando…", systemImage: "circle.fill")
                .labelStyle(StatusLabelStyle()).foregroundStyle(Q.Color.textTertiary)
        case .failed(let msg):
            Button(action: retry) {
                Label("Não foi possível salvar — tentar de novo", systemImage: "exclamationmark.circle")
                    .labelStyle(StatusLabelStyle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Q.Color.dangerText)
            .help(msg)
        }
    }

    private struct StatusLabelStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: Q.Space.s) {
                configuration.icon.font(.system(size: 8, weight: .semibold))
                configuration.title.font(Q.Font.caption)
            }
        }
    }
}

/// Floating actions shown under a text selection.
struct SelectionActionBar: View {
    @EnvironmentObject private var model: AppCoordinator
    let anchor: CGPoint

    var body: some View {
        GeometryReader { geo in
            let width: CGFloat = 300
            let x = min(max(anchor.x, Q.Space.m), max(Q.Space.m, geo.size.width - width - Q.Space.m))
            let below = anchor.y + Q.Space.m
            let y = below + 170 > geo.size.height ? max(Q.Space.m, anchor.y - 190) : below
            menu
                .frame(width: width)
                .offset(x: x, y: y)
        }
        .allowsHitTesting(true)
    }

    private var menu: some View {
        VStack(spacing: 0) {
            ForEach(SelectionAction.allCases, id: \.self) { action in
                if action == .compare {
                    Hairline(color: Q.Color.border).padding(.vertical, 5).padding(.horizontal, Q.Space.s)
                }
                ActionRow(action: action, primary: action == .improve) { model.perform(action) }
                    .disabled(model.assistant.isWorking)
            }
        }
        .padding(5)
        .background(Q.Color.menu, in: RoundedRectangle(cornerRadius: Q.Radius.xl))
        .overlay(RoundedRectangle(cornerRadius: Q.Radius.xl).strokeBorder(Q.Color.borderStrong))
        .shadow(color: .black.opacity(0.45), radius: 16, y: 12)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Ações para a seleção")
    }

    private struct ActionRow: View {
        let action: SelectionAction
        let primary: Bool
        let run: () -> Void
        @State private var hovering = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            Button(action: run) {
                HStack(spacing: Q.Space.m + 2) {
                    Image(systemName: action.symbol)
                        .font(.system(size: 12))
                        .foregroundStyle(primary ? Q.Color.accentText : Q.Color.textSecondary)
                        .frame(width: 16)
                    Text(action.title).font(Q.Font.body).foregroundStyle(Q.Color.textPrimary)
                    Spacer()
                    ShortcutHint(keys: action.hint)
                }
                .padding(.horizontal, Q.Space.m + 2)
                .frame(height: 32)
                .background(hovering ? Q.Color.rowSelected : .clear, in: RoundedRectangle(cornerRadius: Q.Radius.md))
                .contentShape(Rectangle())
                .opacity(enabled ? 1 : 0.5)
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
        }
    }
}
