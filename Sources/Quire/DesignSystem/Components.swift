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
    var shortcutHint: String?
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
