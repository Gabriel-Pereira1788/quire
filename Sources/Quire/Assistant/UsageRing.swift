// The ring in the assistant's bottom-right corner: how much of the Claude plan's current
// 5-hour session is left, in green, with Claude's mark in the middle. Hovering opens a
// small card with what was used and what is left (session and week) and when it renews.
//
// Pattern references: Cursor's context ring beside the chat input (ring always visible,
// numbers on hover), Mantine's RingProgress and the NVIDIA/Salesforce progress rings
// (icon in the center, details in a tooltip).

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct UsageRing: View {
    let usage: AIUsage
    @State private var hovering = false

    private static let size: CGFloat = 30
    private var remaining: Double { usage.remainingPercent ?? 0 }

    var body: some View {
        ZStack {
            Circle().stroke(Q.Color.border, lineWidth: 3.5)
            Circle()
                .trim(from: 0, to: remaining / 100)
                .stroke(Q.Color.available, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.4), value: remaining)
            ClaudeMark()
                .fill(Q.Color.claude)
                .frame(width: 14, height: 14)
        }
        .frame(width: Self.size, height: Self.size)
        .padding(5)
        .background(Q.Color.card, in: Circle())
        .overlay(Circle().strokeBorder(hovering ? Q.Color.borderStrong : Q.Color.border))
        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
        .contentShape(Circle())
        .onHover { inside in withAnimation(Q.Motion.quick) { hovering = inside } }
        .overlay(alignment: .bottomTrailing) {
            if hovering {
                UsageCard(usage: usage)
                    .fixedSize()
                    .offset(y: -(Self.size + 18))
                    .transition(.opacity.combined(with: .offset(y: 4)))
                    .allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(usage.isSessionLimit ? "Sessão do Claude" : "Contexto do Claude")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        let left = "\(Int(remaining.rounded())) por cento restantes"
        guard let used = usage.sessionUsedPercent else { return left }
        return "\(Int(used.rounded())) por cento usados, \(left)"
    }
}

/// The hover card: used and left, side by side, for each window Claude Code reports.
private struct UsageCard: View {
    let usage: AIUsage

    var body: some View {
        VStack(alignment: .leading, spacing: Q.Space.m) {
            HStack(spacing: Q.Space.s) {
                ClaudeMark().fill(Q.Color.claude).frame(width: 12, height: 12)
                Text("Claude Code").font(.system(size: 12, weight: .semibold)).foregroundStyle(Q.Color.textPrimary)
                if let model = usage.model {
                    Text(Self.modelName(model)).font(.system(size: 11)).foregroundStyle(Q.Color.textSecondary)
                }
            }
            if let used = usage.sessionUsedPercent {
                window("Sessão (5 h)", used: used, footnote: renewal)
            }
            if let used = usage.weeklyUsedPercent {
                window("Semana", used: used, footnote: nil)
            }
            if !usage.isSessionLimit, let used = usage.contextUsedPercent {
                window("Contexto da conversa", used: used, footnote: nil)
            } else if let context = usage.contextUsedPercent {
                Text("Último pedido ocupou \(Self.percent(context, decimals: context < 10)) do contexto")
                    .font(.system(size: 11)).foregroundStyle(Q.Color.textSecondary)
            }
        }
        .padding(Q.Space.l)
        .frame(width: 240, alignment: .leading)
        .background(Q.Color.card, in: RoundedRectangle(cornerRadius: Q.Radius.xl))
        .overlay(RoundedRectangle(cornerRadius: Q.Radius.xl).strokeBorder(Q.Color.border))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }

    private func window(_ title: String, used: Double, footnote: String?) -> some View {
        let used = min(max(used, 0), 100)
        return VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(Q.Color.textSecondary)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Q.Color.available)
                    Capsule().fill(Q.Color.mark.opacity(0.55)).frame(width: proxy.size.width * used / 100)
                }
            }
            .frame(height: 6)
            HStack {
                legend(color: Q.Color.mark.opacity(0.55), label: "Usado", value: Self.percent(used))
                Spacer()
                legend(color: Q.Color.available, label: "Restante", value: Self.percent(100 - used))
            }
            if let footnote {
                Text(footnote).font(.system(size: 11)).foregroundStyle(Q.Color.textSecondary)
            }
        }
    }

    private func legend(color: Color, label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).font(.system(size: 11)).foregroundStyle(Q.Color.textSecondary)
            Text(value).font(.system(size: 11, weight: .semibold).monospacedDigit()).foregroundStyle(Q.Color.textPrimary)
        }
    }

    private var renewal: String? {
        guard let reset = usage.sessionResetsAt, reset > Date() else { return nil }
        let time = reset.formatted(date: .omitted, time: .shortened)
        let minutes = Int(reset.timeIntervalSinceNow / 60)
        let wait = minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(max(minutes, 1)) min"
        return "Renova às \(time) (em \(wait))"
    }

    static func percent(_ value: Double, decimals: Bool = false) -> String {
        (decimals ? value.formatted(.number.precision(.fractionLength(1))) : "\(Int(value.rounded()))") + "%"
    }

    /// "claude-opus-5-5" → "Opus 5.5"
    static func modelName(_ id: String) -> String {
        let parts = id.split(separator: "-").dropFirst()
        guard let family = parts.first else { return id }
        let version = parts.dropFirst().prefix { $0.allSatisfy(\.isNumber) }.joined(separator: ".")
        return family.capitalized + (version.isEmpty ? "" : " " + version)
    }
}

/// Claude's mark, drawn as a vector so it stays crisp at any size and takes any fill:
/// a burst of tapered rays of slightly uneven length around the center.
struct ClaudeMark: Shape {
    private static let rays: [(angle: Double, length: Double)] = [
        (0, 1.00), (29, 0.86), (61, 0.97), (90, 0.82), (118, 1.00), (151, 0.88),
        (180, 0.96), (209, 0.84), (240, 1.00), (271, 0.87), (300, 0.95), (331, 0.83)
    ]

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let base = radius * 0.13      // half-width of a ray at the center
        var path = Path()
        for ray in Self.rays {
            let angle = (ray.angle - 90) * .pi / 180
            let direction = CGVector(dx: cos(angle), dy: sin(angle))
            let normal = CGVector(dx: -direction.dy, dy: direction.dx)
            let tip = CGPoint(x: center.x + direction.dx * radius * ray.length,
                              y: center.y + direction.dy * radius * ray.length)
            path.move(to: CGPoint(x: center.x + normal.dx * base, y: center.y + normal.dy * base))
            path.addLine(to: CGPoint(x: tip.x + normal.dx * base * 0.35, y: tip.y + normal.dy * base * 0.35))
            path.addLine(to: CGPoint(x: tip.x - normal.dx * base * 0.35, y: tip.y - normal.dy * base * 0.35))
            path.addLine(to: CGPoint(x: center.x - normal.dx * base, y: center.y - normal.dy * base))
            path.closeSubpath()
        }
        path.addEllipse(in: CGRect(x: center.x - base * 1.4, y: center.y - base * 1.4, width: base * 2.8, height: base * 2.8))
        return path
    }
}

#Preview("Anel de uso") {
    UsageRing(usage: AIUsage(sessionUsedPercent: 47, sessionResetsAt: Date().addingTimeInterval(3 * 3600 + 1200),
                             weeklyUsedPercent: 33, contextUsedPercent: 0.52, model: "claude-opus-5-5"))
        .padding(.top, 260).padding(.leading, 260).padding(Q.Space.xl)
}
