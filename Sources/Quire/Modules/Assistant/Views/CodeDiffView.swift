// A proposal's change read like a code diff: − lines in red, + lines in green, a little context around.

import QuireDesignTokens
import QuireReview
import SwiftUI

struct CodeDiffView: View {
    let original: String
    let revised: String

    private var lines: [LineDiff.Line] { LineDiff.visible(LineDiff.diff(original, revised)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: Q.Space.s) {
                    Text(marker(line.op)).foregroundStyle(color(line.op))
                    Text(line.text.isEmpty ? " " : line.text)
                        .foregroundStyle(line.op == .same ? Q.Color.textSecondary : color(line.op))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .font(.system(size: 12, design: .monospaced))
                .padding(.horizontal, Q.Space.s)
                .padding(.vertical, 2)
                .background(fill(line.op))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Q.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: Q.Radius.md).strokeBorder(Q.Color.border))
        .textSelection(.enabled)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Mudança proposta ao documento")
    }

    private func marker(_ op: WordDiff.Op) -> String { op == .inserted ? "+" : (op == .removed ? "−" : " ") }

    private func color(_ op: WordDiff.Op) -> Color {
        op == .inserted ? Q.Color.insertedText : (op == .removed ? Q.Color.removedText : Q.Color.textSecondary)
    }

    private func fill(_ op: WordDiff.Op) -> Color {
        op == .inserted ? Q.Color.insertedFill : (op == .removed ? Q.Color.removedFill : .clear)
    }
}
