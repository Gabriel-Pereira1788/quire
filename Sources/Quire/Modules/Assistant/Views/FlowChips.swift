import SwiftUI
import AppKit
import QuireAssistant
import QuireDesignTokens
import QuireDomain

/// Simple wrapping row of pill buttons.
struct FlowChips: View {
    let items: [String]
    let action: (String) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Q.Space.s) { chips }
            VStack(alignment: .leading, spacing: Q.Space.s) { chips }
        }
    }

    @ViewBuilder private var chips: some View {
        ForEach(items, id: \.self) { item in
            Button(item) { action(item) }
                .buttonStyle(.plain)
                .font(Q.Font.caption)
                .foregroundStyle(Q.Color.textSecondary)
                .padding(.horizontal, Q.Space.m + 2)
                .frame(height: 26)
                .overlay(Capsule().strokeBorder(Q.Color.borderStrong))
        }
    }
}
