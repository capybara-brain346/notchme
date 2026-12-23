import AppKit
import SwiftUI
import NotchmeCore

/// A non-activating panel is never key: without this the first click on a button would be lost.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Owns the NotchPanel, a transparent window of constant size at the top of the screen. The content animates inside it.
/// Transparent pixels of the window pass clicks to the windows below.
/// Never set `ignoresMouseEvents`: a window that did loses that per-pixel click-through.
@MainActor
final class PanelController {
    private let panel = NotchPanel()
    private let ui = PanelUI()
    private var screenObserver: NSObjectProtocol?
    private var contentSize = CGSize.zero

    /// Where the content is, in screen coordinates: top centered on the notch.
    private var content: NSRect { NSRect(origin: ui.geometry.origin(for: contentSize), size: contentSize) }

    /// The pointer is on the black: the notch, or the body below the menu bar.
    private var pointerOnContent: Bool {
        let mouse = NSEvent.mouseLocation
        let geometry = ui.geometry
        guard NSMouseInRect(mouse, content, false) else { return false }

        return mouse.y <= geometry.screen.frame.maxY - geometry.menuBarHeight
            || abs(mouse.x - geometry.centerX) <= (geometry.notchWidth ?? 0) / 2
    }

    init(store: Store, notices: @escaping () -> [String]) {
        let root = PanelRoot(store: store, ui: ui) { [weak self] size in self?.contentResized(to: size) }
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

    private func place() {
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
