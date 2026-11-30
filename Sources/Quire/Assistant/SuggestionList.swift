// Starting points for an empty conversation, each with its ⌥⌘ shortcut.

import QuireDesignTokens
import SwiftUI

struct SuggestionList: View {
    let items: [String]
    let action: (String) -> Void

    var body: some View {
        VStack(spacing: Q.Space.s) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                Button { action(item) } label: {
                    HStack {
                        Text(item).font(Q.Font.body).foregroundStyle(Q.Color.textPrimary)
                        Spacer(minLength: Q.Space.m)
                        ShortcutHint(keys: "⌥⌘\(index + 1)")
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(Q.Color.card, in: RoundedRectangle(cornerRadius: Q.Radius.lg))
                    .overlay(RoundedRectangle(cornerRadius: Q.Radius.lg).strokeBorder(Q.Color.border))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [.command, .option])
            }
        }
    }
}
