import AppKit
import SwiftUI
import NotchmeCore

/// A non-activating panel is never key: without this the first click on a button would be lost.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Owns the NotchPanel. Transparent pixels of the window pass clicks to the menu bar below.
/// Never set `ignoresMouseEvents`: a window that did loses that per-pixel click-through.
@MainActor
final class PanelController {
    private let panel = NotchPanel()
    private let ui = PanelUI()
    private var screenObserver: NSObjectProtocol?

    init(store: Store) {
        let root = PanelRoot(store: store, ui: ui) { [weak self] size in self?.resize(to: size) }
        panel.contentView = FirstMouseHostingView(rootView: root)

        // NSScreen.screens lags behind this notification, so read it again a moment later.
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Config.screenChangeDelay))
                guard let self else { return }

                self.ui.geometry = NotchGeometry.current()
                // The content size may not change, so move the window here.
                self.resize(to: self.panel.frame.size)
            }
        }
    }

    func show() {
        resize(to: ui.geometry.emptySize)
        panel.orderFrontRegardless()
    }

    private func resize(to size: CGSize) {
        panel.geometry = ui.geometry
        let whole = CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        let frame = NSRect(origin: ui.geometry.origin(for: whole), size: whole)

        guard panel.frame != frame else { return }

        panel.setFrame(frame, display: true)
        // A window that shrinks away from a still pointer gets no exit event.
        if !frame.contains(NSEvent.mouseLocation) { ui.pointerLeft() }
    }
}
