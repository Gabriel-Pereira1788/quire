import QuireDesignTokens
import SwiftUI

// MARK: - Buttons

enum QButtonKind { case primary, secondary, ghost, destructive }

struct QButtonStyle: ButtonStyle {
    var kind: QButtonKind = .secondary
    var small = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        QButtonBody(configuration: configuration, kind: kind, small: small, isEnabled: isEnabled)
    }

    private struct QButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let kind: QButtonKind
        let small: Bool
        let isEnabled: Bool
        @State private var hovering = false

        var body: some View {
            configuration.label
                .font(kind == .primary || kind == .destructive ? Q.Font.bodyStrong : Q.Font.body)
                .foregroundStyle(foreground)
                .padding(.horizontal, small ? Q.Space.m + 2 : Q.Space.l)
                .frame(height: small ? Q.Size.controlSmall : Q.Size.control)
                .background(background, in: RoundedRectangle(cornerRadius: Q.Radius.md))
                .overlay {
                    if kind == .secondary {
                        RoundedRectangle(cornerRadius: Q.Radius.md).strokeBorder(Q.Color.borderStrong)
                    }
                }
                .opacity(configuration.isPressed ? 0.85 : 1)
                .onHover { hovering = $0 }
                .animation(Q.Motion.quick, value: hovering)
        }

        private var foreground: Color {
            guard isEnabled else { return Q.Color.textTertiary.opacity(0.6) }
            switch kind {
            case .primary: return Q.Color.onAccent
            case .destructive: return .white
            case .secondary: return Q.Color.textPrimary
            case .ghost: return hovering ? Q.Color.textPrimary : Q.Color.textSecondary
            }
        }

        private var background: Color {
            guard isEnabled else { return Q.Color.raised.opacity(0.5) }
            switch kind {
            case .primary: return hovering ? Q.Color.accentHover : Q.Color.accent
            case .destructive: return Q.Color.danger
            case .secondary: return hovering ? Q.Color.hover : Q.Color.raised
            case .ghost: return hovering ? Q.Color.hover : .clear
            }
        }
    }
}

extension ButtonStyle where Self == QButtonStyle {
    static var qPrimary: QButtonStyle { QButtonStyle(kind: .primary) }
    static var qSecondary: QButtonStyle { QButtonStyle(kind: .secondary) }
    static var qGhost: QButtonStyle { QButtonStyle(kind: .ghost) }
    static var qDestructive: QButtonStyle { QButtonStyle(kind: .destructive) }
}

/// 28×28 icon-only button. Always carries an accessibility label + tooltip.
struct QIconButton: View {
    let systemImage: String
    let label: String
    var shortcutHint: String? = nil
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .regular))
                .frame(width: Q.Size.control, height: Q.Size.control)
                .foregroundStyle(hovering ? Q.Color.textPrimary : Q.Color.textSecondary)
                .background(hovering ? Q.Color.hover : .clear, in: RoundedRectangle(cornerRadius: Q.Radius.md))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(shortcutHint.map { "\(label) (\($0))" } ?? label)
        .accessibilityLabel(label)
    }
}

// MARK: - Text bits

struct ShortcutHint: View {
    let keys: String
    var body: some View {
        Text(keys).font(Q.Font.mono).foregroundStyle(Q.Color.textTertiary)
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(Q.Font.label).tracking(0.2).foregroundStyle(Q.Color.textTertiary)
    }
}

// MARK: - Fields

struct QSearchField: View {
    @Binding var text: String
    var placeholder = "Search"
    var shortcut: String? = "⇧⌘F"
    var focus: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: Q.Space.s) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Q.Color.textTertiary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(Q.Font.body)
                .foregroundStyle(Q.Color.textPrimary)
                .focused(focus)
                .accessibilityLabel("Search documents")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Q.Color.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            } else if let shortcut {
                ShortcutHint(keys: shortcut)
            }
        }
        .padding(.horizontal, Q.Space.m)
        .frame(height: Q.Size.control)
        .background(Q.Color.field, in: RoundedRectangle(cornerRadius: Q.Radius.md))
        .overlay(
            RoundedRectangle(cornerRadius: Q.Radius.md)
                .strokeBorder(focus.wrappedValue ? Q.Color.accent : Q.Color.border)
        )
    }
}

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
            ForEach(0..<3) { i in
                Circle()
                    .fill(Q.Color.textTertiary)
                    .frame(width: 5, height: 5)
                    .opacity(phase ? 1 : 0.3)
                    .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(i) * 0.2), value: phase)
            }
        }
        .onAppear { phase = true }
        .accessibilityLabel("Working")
    }
}

struct Hairline: View {
    var color: Color = Q.Color.border
    var body: some View { Rectangle().fill(color).frame(height: Q.Size.hairline) }
}
