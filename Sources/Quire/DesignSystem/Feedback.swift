import QuireDesignTokens
import SwiftUI

// MARK: - Buttons

// MARK: - Banners & states

enum BannerTone { case notice, danger }

struct QBanner<Trailing: View>: View {
    let tone: BannerTone
    let title: String
    let message: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .top, spacing: Q.Space.m + 2) {
            Image(systemName: tone == .notice ? "info.circle" : "exclamationmark.triangle")
                .font(.system(size: 12))
                .foregroundStyle(tone == .notice ? Q.Color.notice : Q.Color.dangerText)
                .padding(.top, 1)
            (Text(title + " ").fontWeight(.medium) + Text(message))
                .font(Q.Font.caption)
                .foregroundStyle(tone == .notice ? Q.Color.notice.opacity(0.9) : Q.Color.dangerText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, Q.Space.l)
        .padding(.vertical, Q.Space.m + 2)
        .background(tone == .notice ? Q.Color.noticeFill : Q.Color.dangerFill,
                    in: RoundedRectangle(cornerRadius: Q.Radius.lg))
        .overlay(RoundedRectangle(cornerRadius: Q.Radius.lg)
            .strokeBorder(tone == .notice ? Q.Color.noticeBorder : Q.Color.dangerBorder))
    }
}

extension QBanner where Trailing == EmptyView {
    init(tone: BannerTone, title: String, message: String) {
        self.init(tone: tone, title: title, message: message) { EmptyView() }
    }
}

/// Three pulsing dots — the assistant's "thinking" state.
struct ThinkingIndicator: View {
    @State private var phase = false
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3) { dot in
                Circle()
                    .fill(Q.Color.textTertiary)
                    .frame(width: 5, height: 5)
                    .opacity(phase ? 1 : 0.3)
                    .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(dot) * 0.2), value: phase)
            }
        }
        .onAppear { phase = true }
        .accessibilityLabel("Trabalhando")
    }
}

struct Hairline: View {
    var color: Color = Q.Color.border
    var body: some View { Rectangle().fill(color).frame(height: Q.Size.hairline) }
}
