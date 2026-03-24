import AppKit
import SwiftUI

class OverlayWindow {
    private var panel: NSPanel?
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    func show() {
        if panel == nil {
            createPanel()
        }
        positionAtBottom()
        panel?.orderFront(nil)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.3
            panel?.animator().alphaValue = 1.0
        }
    }

    func hide() {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            panel?.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            self?.panel?.orderOut(nil)
        })
    }

    func showError() {
        show()
    }

    private func createPanel() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 60),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.alphaValue = 0.0

        let hostingView = NSHostingView(rootView: OverlayView(appState: appState))
        panel.contentView = hostingView

        self.panel = panel
    }

    private func positionAtBottom() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = panel?.frame.size ?? NSSize(width: 220, height: 60)

        let x = screenFrame.midX - panelSize.width / 2
        let y = screenFrame.origin.y + 40

        panel?.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
