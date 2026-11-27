import QuireDesignTokens
import QuireDomain
import QuireReview
import SwiftUI

/// Review-before-apply: original vs proposed, with word-level changes marked.
/// Nothing touches the document until "Aplicar"; applying is one ⌘Z away.
struct CompareSheet: View {
    @EnvironmentObject private var model: AppCoordinator
    let proposal: Proposal
    @State private var layout: Layout = .sideBySide
    @State private var editing = false
    @State private var revised: String

    enum Layout: String, CaseIterable { case sideBySide = "Side by side", inline = "Inline" }

    init(proposal: Proposal) {
        self.proposal = proposal
        _revised = State(initialValue: proposal.revised)
    }

    private var segments: [WordDiff.Segment] { WordDiff.diff(proposal.original, revised) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline()
            content
            Hairline()
            details
            footer
        }
        .frame(width: 960)
        .frame(minHeight: 420)
        .background(Q.Color.menu)
    }

    private var header: some View {
        HStack(spacing: Q.Space.l) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Revisar").font(Q.Font.title)
                Text("Melhorar · \(model.current?.title ?? "")")
                    .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
            }
            Spacer()
            Picker("Disposição", selection: $layout) {
                ForEach(Layout.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 200)
            .disabled(editing)
        }
        .padding(.horizontal, Q.Space.xxl)
        .padding(.vertical, Q.Space.l + 4)
    }

    @ViewBuilder private var content: some View {
        if editing {
            VStack(alignment: .leading, spacing: Q.Space.m + 2) {
                SectionLabel("Edite a proposta antes de aplicar")
                TextEditor(text: $revised)
                    .font(Q.Font.proseHeadline)
                    .scrollContentBackground(.hidden)
                    .padding(Q.Space.m)
                    .background(Q.Color.field, in: RoundedRectangle(cornerRadius: Q.Radius.md))
                    .overlay(RoundedRectangle(cornerRadius: Q.Radius.md).strokeBorder(Q.Color.border))
                    .frame(minHeight: 180)
            }
            .padding(Q.Space.xxl)
        } else if layout == .sideBySide {
            HStack(alignment: .top, spacing: 0) {
                column("Original", Text(attributed(keep: [.same, .removed])))
                Rectangle().fill(Q.Color.border).frame(width: Q.Size.hairline)
                column("Proposed", Text(attributed(keep: [.same, .inserted])))
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            column("Changes", Text(attributed(keep: [.same, .removed, .inserted])))
        }
    }

    private func column(_ label: String, _ text: Text) -> some View {
        VStack(alignment: .leading, spacing: Q.Space.m + 2) {
            SectionLabel(label)
            ScrollView {
                text
                    .font(Q.Font.proseHeadline)
                    .lineSpacing(6)
                    .foregroundStyle(Q.Color.textProse)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 360)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, Q.Space.xl + 4)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func attributed(keep ops: Set<WordDiff.Op>) -> AttributedString {
        var out = AttributedString()
        for seg in segments where ops.contains(seg.op) {
            var part = AttributedString(seg.text)
            switch seg.op {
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

    private var details: some View {
        HStack(alignment: .top, spacing: Q.Space.xxl) {
            VStack(alignment: .leading, spacing: Q.Space.s) {
                SectionLabel("O que mudou")
                if proposal.notes.isEmpty {
                    Text("Ajustes de redação.").font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                }
                ForEach(proposal.notes, id: \.self) {
                    Text($0).font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: Q.Space.s) {
                SectionLabel("Verificação de intenção")
                IntentTag(kind: proposal.intent)
                if proposal.isDemo {
                    Text("Modo demonstração: produzido por limpeza local, não por um modelo.")
                        .font(Q.Font.caption).foregroundStyle(Q.Color.notice)
                }
            }
            .frame(width: 280, alignment: .leading)
        }
        .padding(.horizontal, Q.Space.xxl)
        .padding(.vertical, Q.Space.l + 2)
    }

    private var undoHint: AttributedString {
        var hint = AttributedString("Apply can be undone with ")
        hint.foregroundColor = Q.Color.textTertiary
        hint.font = Q.Font.caption
        var cmd = AttributedString("⌘Z")
        cmd.foregroundColor = Q.Color.textSecondary
        cmd.font = Q.Font.mono
        hint += cmd
        return hint
    }

    private var footer: some View {
        HStack(spacing: Q.Space.m) {
            Text(undoHint)
            Spacer()
            Button("Descartar") { model.discard(proposal) }
                .buttonStyle(.qSecondary)
                .keyboardShortcut(.cancelAction)
            Button(editing ? "Show comparison" : "Edit before applying") { editing.toggle() }
                .buttonStyle(.qSecondary)
            Button {
                model.apply(proposal, revised: revised)
            } label: {
                HStack(spacing: Q.Space.m) { Text("Aplicar"); Text("⌘↩").font(Q.Font.mono).opacity(0.7) }
            }
            .buttonStyle(.qPrimary)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(revised.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, Q.Space.xxl)
        .padding(.vertical, Q.Space.l + 2)
        .background(Q.Color.assistant)
        .overlay(alignment: .top) { Hairline() }
    }
}
