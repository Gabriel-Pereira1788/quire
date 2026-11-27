// The assistant column: a calm header, the conversation, and a field that says what it is for.

import AppKit
import QuireAssistant
import QuireDesignTokens
import QuireDomain
import SwiftUI

struct AssistantPanel: View {
    @EnvironmentObject private var model: AppCoordinator
    @FocusState private var composerFocused: Bool

    private var assistant: AssistantViewModel { model.assistant }

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline(color: Q.Color.border)
            conversation
            Hairline(color: Q.Color.border)
            composer
        }
        .background(Q.Color.assistant)
        .onChange(of: model.composerFocusRequest) { composerFocused = true }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("Assistente").font(.system(size: 13, weight: .semibold)).foregroundStyle(Q.Color.textPrimary)
                Text(subtitle).font(.system(size: 11)).foregroundStyle(Q.Color.textSecondary)
            }
            Spacer()
            Button("Limpar") { assistant.clear() }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Q.Color.accent)
                .disabled(assistant.messages.isEmpty)
                .accessibilityLabel("Limpar conversa")
        }
        .padding(.horizontal, Q.Space.xl)
        .frame(height: 52)
    }

    private var subtitle: String {
        let scope = model.selection.isEmpty ? "Documento inteiro" : "Seleção e documento"
        return scope + " · " + (assistant.isDemo ? "Demonstração" : assistant.provider.displayName)
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    emptyState
                    if !assistant.messages.isEmpty { Hairline(color: Q.Color.border) }
                    ForEach(assistant.messages) { message in
                        MessageView(message: message).id(message.id)
                    }
                    if assistant.isWorking { working.id("working") }
                    if let error = assistant.lastError {
                        QBanner(tone: .danger, title: "A IA não respondeu.", message: error) {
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
            if assistant.isDemo {
                QBanner(tone: .notice, title: "Modo demonstração.", message: "A IA não lê seu texto.")
            }
            Text("Pergunte sobre o texto ou selecione um trecho. Eu não altero nada: "
                 + "o que eu sugerir vira uma proposta para você revisar.")
                .font(Q.Font.body).lineSpacing(3).foregroundStyle(Q.Color.pencil)
                .fixedSize(horizontal: false, vertical: true)
            SuggestionList(items: ["Encontre contradições", "Qual é meu argumento principal?",
                                   "Defenda a posição contrária"]) { prompt in
                assistant.draft = prompt
                model.sendDraft()
            }
            .disabled(model.current == nil)
        }
    }

    private var working: some View {
        HStack(spacing: Q.Space.m) {
            ThinkingIndicator()
            Text("Pensando · lendo o documento").font(Q.Font.body).foregroundStyle(Q.Color.pencil)
            Spacer()
            Button("Parar") { assistant.cancel() }.buttonStyle(QButtonStyle(kind: .secondary, small: true))
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: Q.Space.m) {
            if let quote = assistant.pendingQuote { quoteRow(quote) }
            HStack(alignment: .center, spacing: Q.Space.m) {
                TextField("Pergunte sobre o documento",
                          text: Binding(get: { assistant.draft }, set: { assistant.draft = $0 }),
                          axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(Q.Font.body)
                    .lineLimit(1...6)
                    .focused($composerFocused)
                    .onKeyPress(.return, phases: .down) { press in
                        if press.modifiers.contains(.shift) { return .ignored }
                        model.sendDraft(); return .handled
                    }
                    .onKeyPress(.escape) { model.editor.focus(); return .handled }
                    .accessibilityLabel("Mensagem para o assistente")
                ShortcutHint(keys: "↩")
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 34)
            .background(Q.Color.card, in: RoundedRectangle(cornerRadius: Q.Radius.lg))
            .overlay(RoundedRectangle(cornerRadius: Q.Radius.lg)
                .strokeBorder(composerFocused ? Q.Color.accent : Q.Color.borderStrong))
            .overlay(focusRing)
            Text("⌘L foca aqui · esc volta ao texto").font(.system(size: 11)).foregroundStyle(Q.Color.textSecondary)
        }
        .padding(.horizontal, Q.Space.xl)
        .padding(.top, Q.Space.l)
        .padding(.bottom, Q.Space.xl)
    }

    private var focusRing: some View {
        RoundedRectangle(cornerRadius: Q.Radius.lg + 2)
            .strokeBorder(Q.Color.accent.opacity(0.35), lineWidth: 3)
            .padding(-2)
            .opacity(composerFocused ? 1 : 0)
    }

    private func quoteRow(_ quote: String) -> some View {
        HStack(alignment: .top, spacing: Q.Space.s) {
            Text("“\(quote)”")
                .font(.system(size: 14, design: .serif).italic())
                .foregroundStyle(Q.Color.textSecondary)
                .lineLimit(3)
            Spacer()
            Button { assistant.pendingQuote = nil } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Q.Color.textSecondary)
            .accessibilityLabel("Remover trecho citado")
        }
    }
}
