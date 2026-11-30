// Review before applying: side by side, inline, or editing your own version.
// Nothing touches the document until Aplicar, and ⌘Z undoes it afterwards.

import QuireDesignTokens
import QuireDomain
import QuireReview
import SwiftUI

struct CompareSheet: View {
    @EnvironmentObject private var model: AppCoordinator
    let proposal: Proposal
    @State private var mode: Mode = .sideBySide
    @State private var revised: String
    @FocusState private var editorFocused: Bool

    enum Mode: String, CaseIterable { case sideBySide = "Lado a lado", inline = "Em linha", editing = "Editando" }

    init(proposal: Proposal) {
        self.proposal = proposal
        _revised = State(initialValue: proposal.revised)
    }

    private var segments: [WordDiff.Segment] { WordDiff.diff(proposal.original, revised) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline(color: Q.Color.border)
            content
            Hairline(color: Q.Color.border)
            footer
        }
        .frame(width: 840)
        .background(Q.Color.paper)
        .onExitCommand { mode == .editing ? (mode = .sideBySide) : (model.reviewing = nil) }
    }

    private var header: some View {
        HStack(spacing: Q.Space.l) {
            Text("Revisar proposta").font(.system(size: 13, weight: .semibold))
            IntentTag(kind: proposal.intent)
            Spacer()
            Picker("Modo de comparação", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 270)
        }
        .padding(.horizontal, Q.Space.xxl - 4)
        .frame(height: 52)
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case .sideBySide:
            HStack(alignment: .top, spacing: 0) {
                column("Original", marked(keep: [.same, .removed]))
                Rectangle().fill(Q.Color.border).frame(width: Q.Size.hairline)
                column("Proposta", marked(keep: [.same, .inserted]))
            }
        case .inline:
            column("Mudanças", marked(keep: [.same, .removed, .inserted]))
        case .editing:
            editing
        }
    }

    private func column(_ label: String, _ text: AttributedString) -> some View {
        VStack(alignment: .leading, spacing: Q.Space.m) {
            caption(label, color: Q.Color.textSecondary)
            ScrollView {
                Text(text)
                    .font(.system(size: 18, design: .serif))
                    .lineSpacing(6)
                    .foregroundStyle(Q.Color.textProse)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 200, maxHeight: 360)
        }
        .padding(.horizontal, Q.Space.xxl)
        .padding(.vertical, Q.Space.xl)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var editing: some View {
        VStack(alignment: .leading, spacing: Q.Space.xl) {
            VStack(alignment: .leading, spacing: Q.Space.m) {
                caption("Original", color: Q.Color.textSecondary)
                Text(proposal.original)
                    .font(.system(size: 18, design: .serif)).lineSpacing(5)
                    .foregroundStyle(Q.Color.textSecondary)
            }
            VStack(alignment: .leading, spacing: Q.Space.m) {
                caption("Sua versão, a partir da proposta", color: Q.Color.pencil)
                TextEditor(text: $revised)
                    .font(.system(size: 20, design: .serif))
                    .foregroundStyle(Q.Color.pencil)
                    .scrollContentBackground(.hidden)
                    .focused($editorFocused)
                    .padding(Q.Space.m)
                    .frame(minHeight: 150)
                    .background(Q.Color.card, in: RoundedRectangle(cornerRadius: Q.Radius.xl))
                    .overlay(RoundedRectangle(cornerRadius: Q.Radius.xl).strokeBorder(Q.Color.accent))
                    .onAppear { editorFocused = true }
            }
        }
        .padding(Q.Space.xxl)
    }

    private func caption(_ text: String, color: Color) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).tracking(0.5).textCase(.uppercase).foregroundStyle(color)
    }

    private func marked(keep ops: Set<WordDiff.Op>) -> AttributedString {
        var out = AttributedString()
        for segment in segments where ops.contains(segment.op) {
            var part = AttributedString(segment.text)
            switch segment.op {
            case .same: break
            case .removed:
                part.foregroundColor = Q.Color.removedText
                part.backgroundColor = Q.Color.removedFill
                part.strikethroughStyle = .single
            case .inserted:
                part.foregroundColor = Q.Color.insertedText
                part.backgroundColor = Q.Color.insertedFill
                part.underlineStyle = .single
            }
            out += part
        }
        return out
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button { model.discard(proposal) } label: { labeled("Descartar", "⌘⌫") }
                .buttonStyle(.qSecondary)
                .keyboardShortcut(.delete, modifiers: .command)
            Text("Só este trecho muda. ⌘Z desfaz depois.").font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
            Spacer()
            if mode == .editing {
                Button { mode = .sideBySide } label: { labeled("Voltar à proposta", "esc") }.buttonStyle(.qSecondary)
            }
            Button { model.apply(proposal, revised: revised) } label: {
                labeled(mode == .editing ? "Aplicar sua versão" : "Aplicar", "⌘↩")
            }
            .buttonStyle(.qPrimary)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(revised.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, Q.Space.xxl - 4)
        .frame(height: 60)
    }

    private func labeled(_ title: String, _ keys: String) -> some View {
        HStack(spacing: Q.Space.m) { Text(title); Text(keys).font(.system(size: 11)).opacity(0.7) }
    }
}
