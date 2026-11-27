// Gives the window its own chrome: content runs under a transparent title bar, the window drags by its
// headers, and the traffic lights sit centered in the 52 pt row that every column shares.

import AppKit
import SwiftUI

struct WindowChrome: NSViewRepresentable {
    static let headerHeight: CGFloat = 52

    func makeNSView(context: Context) -> ChromeView { ChromeView() }

    func updateNSView(_ view: ChromeView, context: Context) {}

    final class ChromeView: NSView {
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
            centerTrafficLights(in: window)
            let names: [Notification.Name] = [NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification]
            let center = NotificationCenter.default
            observers = names.map { name in
                center.addObserver(forName: name, object: window, queue: .main) { [weak self, weak window] _ in
                    MainActor.assumeIsolated { self?.recenter(window) }
                }
            }
        }

        private func recenter(_ window: NSWindow?) {
            if let window { centerTrafficLights(in: window) }
        }

        private func centerTrafficLights(in window: NSWindow) {
            guard let close = window.standardWindowButton(.closeButton),
                  let container = close.superview?.superview,
                  let frameView = container.superview else { return }
            let height = WindowChrome.headerHeight
            let width = frameView.bounds.width
            container.frame = NSRect(x: 0, y: frameView.bounds.height - height, width: width, height: height)
            close.superview?.frame = container.bounds
            for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                guard let button = window.standardWindowButton(kind) else { continue }
                button.setFrameOrigin(NSPoint(x: button.frame.origin.x, y: (height - button.frame.height) / 2))
            }
        }
    }
}
