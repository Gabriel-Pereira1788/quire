import SwiftUI
import AppKit
import QuireAssistant
import QuireDesignTokens
import QuireDomain

struct AssistantPanel: View {
    @EnvironmentObject private var model: AppCoordinator
    @FocusState private var composerFocused: Bool

    private var assistant: AssistantViewModel { model.assistant }

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline(color: Q.Color.borderSubtle)
            contextLine
            Hairline(color: Q.Color.borderSubtle)
            conversation
            Hairline(color: Q.Color.borderSubtle)
            composer
        }
        .background(Q.Color.assistant)
        .onChange(of: model.composerFocusRequest) { composerFocused = true }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: Q.Space.m) {
            QIconButton(systemImage: "sidebar.right", label: "Hide Assistant", shortcutHint: "⌥⌘0") {
                model.toggleAssistant()
            }
            Text("Assistente").font(.system(size: 13, weight: .semibold))
            if assistant.isDemo {
                Text("Modo demonstração")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Q.Color.notice)
                    .padding(.horizontal, Q.Space.s)
                    .frame(height: 18)
                    .overlay(RoundedRectangle(cornerRadius: Q.Radius.sm).strokeBorder(Q.Color.noticeBorder))
                    .help(assistant.demoReason ?? "Replies are clearly labelled sample text.")
            }
            Spacer()
            QIconButton(systemImage: "trash", label: "Clear conversation") { assistant.clear() }
                .disabled(assistant.messages.isEmpty)
        }
        .padding(.leading, Q.Space.xl)
        .padding(.trailing, Q.Space.l)
        .frame(height: 44)
    }

    private var contextLine: some View {
        HStack(spacing: Q.Space.s) {
            Image(systemName: "doc.text").font(.system(size: 10))
            if let doc = model.current {
                Text(contextLineText(doc.title))
            } else {
                Text("Nenhum documento aberto")
            }
            Spacer()
        }
        .font(.system(size: 11.5))
        .foregroundStyle(Q.Color.textTertiary)
        .padding(.horizontal, Q.Space.xl)
        .padding(.vertical, Q.Space.m + 2)
    }

    private func contextLineText(_ title: String) -> AttributedString {
        var out = AttributedString("Reading ")
        var name = AttributedString(title)
        name.foregroundColor = Q.Color.textSecondary
        out += name
        out += AttributedString(model.selection.isEmpty ? " · whole document" : " · with selection")
        return out
    }

    // MARK: Conversation

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if assistant.isDemo && assistant.messages.isEmpty {
                        QBanner(tone: .notice, title: "Demo mode.",
                                message: assistant.demoReason ?? "Replies are labelled sample text.")
                    }
                    if assistant.messages.isEmpty { emptyState }
                    ForEach(assistant.messages) { message in
                        MessageView(message: message).id(message.id)
                    }
                    if assistant.isWorking {
                        HStack(spacing: Q.Space.m) {
                            ThinkingIndicator()
                            Text("Pensando · lendo o documento")
                                .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
                            Spacer()
                            Button("Parar") { assistant.cancel() }
                                .buttonStyle(QButtonStyle(kind: .secondary, small: true))
                        }
                        .id("working")
                    }
                    if let err = assistant.lastError {
                        QBanner(tone: .danger, title: "The request failed.", message: err + " Your text was not changed.") {
                            Button("Dispensar") { assistant.lastError = nil }
                                .buttonStyle(QButtonStyle(kind: .ghost, small: true))
                        }
                    }
                }
                .padding(Q.Space.xl)
            }
            .onChange(of: assistant.messages.count) {
                withAnimation(Q.Motion.quick) { proxy.scrollTo(assistant.messages.last?.id, anchor: .bottom) }
            }
            .onChange(of: assistant.isWorking) {
                if assistant.isWorking { withAnimation(Q.Motion.quick) { proxy.scrollTo("working", anchor: .bottom) } }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: Q.Space.l) {
            Text("Pense em voz alta sobre este documento.")
                .font(Q.Font.bodyStrong).foregroundStyle(Q.Color.textPrimary)
            Text("Faça uma pergunta ou selecione um trecho e escolha Melhorar, Desenvolver ou Discutir. "
                 + "Nada muda no seu texto a menos que você aplique.")
                .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            FlowChips(items: ["Find contradictions", "What’s my main argument?", "Steelman the opposite"]) { prompt in
                assistant.draft = prompt
                model.sendDraft()
            }
            .disabled(model.current == nil)
        }
    }

    // MARK: Composer

    private var composer: some View {
        VStack(alignment: .leading, spacing: Q.Space.s) {
            if let quote = assistant.pendingQuote {
                HStack(alignment: .top, spacing: Q.Space.s) {
                    Text("“\(quote)”")
                        .font(Q.Font.proseQuote)
                        .foregroundStyle(Q.Color.textSecondary)
                        .lineLimit(3)
                        .padding(.leading, Q.Space.m + 2)
                        .overlay(alignment: .leading) { Rectangle().fill(Q.Color.accent.opacity(0.4)).frame(width: 2) }
                    Spacer()
                    Button { assistant.pendingQuote = nil } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)) }
                        .buttonStyle(.plain).foregroundStyle(Q.Color.textTertiary)
                        .accessibilityLabel("Remover trecho citado")
                }
            }
            TextField("Pergunte sobre o documento…",
                      text: Binding(get: { assistant.draft }, set: { assistant.draft = $0 }),
                      axis: .vertical)
                .textFieldStyle(.plain)
                .font(Q.Font.body)
                .lineLimit(2...8)
                .focused($composerFocused)
                .onKeyPress(.return, phases: .down) { press in
                    // Return sends; ⇧Return inserts a newline.
                    if press.modifiers.contains(.shift) { return .ignored }
                    model.sendDraft(); return .handled
                }
                .accessibilityLabel("Pergunte sobre o documento")
            HStack(spacing: Q.Space.m) {
                Text(assistant.pendingQuote != nil ? "Context: selection + document" : "Context: whole document")
                    .font(.system(size: 11)).foregroundStyle(Q.Color.textTertiary)
                Spacer()
                ShortcutHint(keys: "↩")
                Button { model.sendDraft() } label: {
                    Image(systemName: "arrow.up").font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .foregroundStyle(Q.Color.onAccent)
                        .background(canSend ? Q.Color.accent : Q.Color.accent.opacity(0.35),
                                    in: RoundedRectangle(cornerRadius: Q.Radius.md))
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .accessibilityLabel("Enviar")
            }
        }
        .padding(.leading, Q.Space.m + 2)
        .padding([.trailing, .top], Q.Space.m)
        .padding(.bottom, Q.Space.s)
        .background(Q.Color.field, in: RoundedRectangle(cornerRadius: Q.Radius.lg))
        .overlay(RoundedRectangle(cornerRadius: Q.Radius.lg)
            .strokeBorder(composerFocused ? Q.Color.accent : Q.Color.borderStrong))
        .padding(Q.Space.l)
    }

    private var canSend: Bool {
        model.current != nil && !assistant.isWorking &&
        !assistant.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
