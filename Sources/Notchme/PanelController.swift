import AppKit
import SwiftUI
import NotchmeCore

/// A non-activating panel is never key: without this the first click on a button would be lost.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Owns the NotchPanel, a transparent window of constant size at the dock edge of the screen. The content animates inside it.
/// Transparent pixels of the window pass clicks to the windows below.
/// Never set `ignoresMouseEvents`: a window that did loses that per-pixel click-through.
@MainActor
final class PanelController {
    private let panel = NotchPanel()
    private let ui = PanelUI()
    private var screenObserver: NSObjectProtocol?
    private var contentSize = CGSize.zero

    /// Where the content is, in screen coordinates: top centered on the notch, or at the middle of a side edge.
    private var content: NSRect { NSRect(origin: ui.geometry.origin(for: contentSize), size: contentSize) }

    /// The pointer is on the black: the notch, or the body below the menu bar. At a side, anywhere on the content.
    private var pointerOnContent: Bool {
        let mouse = NSEvent.mouseLocation
        let geometry = ui.geometry
        guard NSMouseInRect(mouse, content, false) else { return false }
        guard geometry.edge == .top else { return true }

        return mouse.y <= geometry.screen.frame.maxY - geometry.menuBarHeight
            || abs(mouse.x - geometry.centerX) <= (geometry.notchWidth ?? 0) / 2
    }

    init(store: Store, notices: @escaping () -> [String]) {
        let root = PanelRoot(store: store, ui: ui, onSize: { [weak self] size in self?.contentResized(to: size) },
                             onDrag: { [weak self] in self?.drag() })
        let hostingView = FirstMouseHostingView(rootView: root)
        // The content must not resize the window.
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        ui.pointerInside = { [weak self] in self?.pointerOnContent ?? false }
        ui.notices = notices

        // NSScreen.screens lags behind this notification, so read it again a moment later.
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Config.screenChangeDelay))
                guard let self else { return }

                self.ui.geometry = NotchGeometry.current()
                self.place()
            }
        }
    }

    func show() {
        place()
        panel.orderFrontRegardless()
    }

    /// Follows a drag to its drop. The gesture only starts it and the mouse button ends it: a gesture that SwiftUI cancels
    /// cannot leave the Panel hidden. Called on each move of the gesture.
    private func drag() {
        guard !ui.dragging else { return }

        ui.startDrag()
        let overlay = DragOverlay()

        Task {
            while NSEvent.pressedMouseButtons & 1 != 0 {
                overlay.follow(NSEvent.mouseLocation, on: ui.geometry)
                try? await Task.sleep(for: .seconds(Config.dragFrameInterval))
            }

            let edge = await overlay.drop(at: NSEvent.mouseLocation, on: ui.geometry)
            DockEdge.current = edge
            // Only the edge: the main screen can be another one now, and the zones were on this one.
            ui.geometry.edge = edge
            place()
            ui.endDrag()
        }
    }

    /// Also after a theme change: the width of the window follows the body.
    func place() {
        let size = CGSize(width: ui.geometry.canvasWidth, height: Config.expandedMaxHeight)

        panel.setFrame(NSRect(origin: ui.geometry.origin(for: size), size: size), display: true)
    }

    private func contentResized(to size: CGSize) {
        let mouse = NSEvent.mouseLocation
        let wasInside = NSMouseInRect(mouse, content, false)
        contentSize = size

        // Content that shrinks away from a still pointer gets no exit event.
        if wasInside, !NSMouseInRect(mouse, content, false) { ui.pointerLeft() }
    }
}
