// The edge between the text and the assistant: drag it to make the panel wider or narrower.

import AppKit
import QuireDesignTokens
import SwiftUI

struct AssistantResizeHandle: View {
    @EnvironmentObject private var model: AppCoordinator
    let room: CGFloat
    @State private var startWidth: CGFloat?
    @State private var hovering = false

    var body: some View {
        Rectangle()
            .fill(hovering || startWidth != nil ? Q.Color.accent.opacity(0.5) : Q.Color.border)
            .frame(width: hovering || startWidth != nil ? 2 : Q.Size.hairline)
            .padding(.horizontal, 3)
            .contentShape(Rectangle())
            .onHover { inside in
                hovering = inside
                if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { drag in
                    let start = startWidth ?? model.assistantWidth
                    startWidth = start
                    model.setAssistantWidth(min(start - drag.translation.width, max(Q.Size.assistantMin, room)))
                }
                .onEnded { _ in startWidth = nil })
            .padding(.horizontal, -3)
            .accessibilityLabel("Largura do assistente")
            .accessibilityAdjustableAction { direction in
                model.setAssistantWidth(model.assistantWidth + (direction == .increment ? 40 : -40))
            }
    }
}
