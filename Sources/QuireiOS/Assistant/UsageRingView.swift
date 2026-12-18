// What's left of the Claude plan, as a ring in the assistant's navigation bar. Tap for the
// numbers. Same reading as the Mac's ring: the plan's 5-hour session, else the context.

import QuireDomain
import UIKit

final class UsageRingView: UIControl {
    private let track = CAShapeLayer()
    private let fill = CAShapeLayer()
    private(set) var usage: AIUsage?

    override init(frame: CGRect) {
        super.init(frame: CGRect(x: 0, y: 0, width: 28, height: 28))
        for layer in [track, fill] {
            layer.fillColor = UIColor.clear.cgColor
            layer.lineWidth = 3
            layer.lineCap = .round
            self.layer.addSublayer(layer)
        }
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "assistant.usage"
        widthAnchor.constraint(equalToConstant: 28).isActive = true
        heightAnchor.constraint(equalToConstant: 28).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(_ usage: AIUsage?) {
        self.usage = usage
        isHidden = usage?.remainingPercent == nil
        let remaining = usage?.remainingPercent ?? 0
        fill.strokeEnd = remaining / 100
        accessibilityLabel = usage?.isSessionLimit == true ? "Sessão do Claude" : "Contexto do Claude"
        accessibilityValue = "\(Int(remaining.rounded())) por cento restantes"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let inset = bounds.insetBy(dx: 2, dy: 2)
        let path = UIBezierPath(arcCenter: CGPoint(x: inset.midX, y: inset.midY), radius: inset.width / 2,
                                startAngle: -.pi / 2, endAngle: 1.5 * .pi, clockwise: true)
        track.path = path.cgPath
        fill.path = path.cgPath
        track.strokeColor = Theme.Color.hairline.resolvedColor(with: traitCollection).cgColor
        fill.strokeColor = Theme.Color.available.resolvedColor(with: traitCollection).cgColor
    }

    /// The lines the tap shows.
    static func details(for usage: AIUsage) -> String {
        var lines: [String] = []
        if let used = usage.sessionUsedPercent {
            lines.append("Sessão (5 h): \(percent(used)) usado, \(percent(100 - used)) restante")
        }
        if let weekly = usage.weeklyUsedPercent {
            lines.append("Semana: \(percent(weekly)) usado")
        }
        if usage.sessionUsedPercent == nil, let context = usage.contextUsedPercent {
            lines.append("Contexto: \(percent(context)) usado")
        }
        if let reset = usage.sessionResetsAt, reset > Date() {
            lines.append("Renova às \(reset.formatted(date: .omitted, time: .shortened))")
        }
        return lines.joined(separator: "\n")
    }

    private static func percent(_ value: Double) -> String { "\(Int(value.rounded()))%" }
}
