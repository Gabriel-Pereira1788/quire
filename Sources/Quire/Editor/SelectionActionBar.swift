// The four actions for a selected passage, floating just above it so the text stays visible.

import QuireAssistant
import QuireDesignTokens
import SwiftUI

struct SelectionActionBar: View {
    @EnvironmentObject private var model: AppCoordinator
    let anchor: CGPoint

    var body: some View {
        GeometryReader { geo in
            let width: CGFloat = 430
            let x = min(max(anchor.x, Q.Space.m), max(Q.Space.m, geo.size.width - width - Q.Space.m))
            let above = anchor.y - 44
            bar
                .fixedSize()
                .offset(x: x, y: above < Q.Space.m ? anchor.y + 28 : above)
        }
    }

    private var bar: some View {
        HStack(spacing: 2) {
            ForEach(SelectionAction.allCases, id: \.self) { action in
                ActionButton(action: action) { model.perform(action) }
                    .disabled(model.assistant.isWorking)
            }
        }
        .padding(3)
        .background(Q.Color.card, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Q.Color.borderStrong))
        .shadow(color: Q.Color.ink.opacity(0.12), radius: 10, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Ações para a seleção")
    }

    private struct ActionButton: View {
        let action: SelectionAction
        let run: () -> Void
        @State private var hovering = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            Button(action: run) {
                HStack(spacing: Q.Space.m) {
                    Text(action.title).font(.system(size: 13, weight: .medium)).foregroundStyle(Q.Color.textPrimary)
                    Text(action.hint).font(.system(size: 11)).foregroundStyle(Q.Color.textSecondary)
                }
                .padding(.horizontal, 10)
                .frame(height: Q.Size.control)
                .background(hovering ? Q.Color.fill : .clear, in: RoundedRectangle(cornerRadius: Q.Radius.md))
                .opacity(enabled ? 1 : 0.5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
        }
    }
}
