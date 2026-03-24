import AppKit
import SwiftUI

class OverlayWindow {
    private var panel: NSPanel
    private var hostingView: NSHostingView<OverlayView>

    init(appState: AppState) {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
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
        panel.isMovableByWindowBackground = false

        let hostingView = NSHostingView(rootView: OverlayView(appState: appState))
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView = hostingView

        self.panel = panel
        self.hostingView = hostingView
    }

    func show() {
        updateSize()
        positionAtBottom()
        panel.orderFront(nil)
        panel.alphaValue = 0.0

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 1.0
        }
    }

    func hide() {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            self?.panel.orderOut(nil)
        })
    }

    func showError() {
        show()
    }

    private func updateSize() {
        let fittingSize = hostingView.fittingSize
        let width = max(fittingSize.width, 160)
        let height = max(fittingSize.height, 44)
        panel.setContentSize(NSSize(width: width, height: height))
    }

    private func positionAtBottom() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelFrame = panel.frame

        let x = screenFrame.midX - panelFrame.width / 2
        let y = screenFrame.origin.y + 40

        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
