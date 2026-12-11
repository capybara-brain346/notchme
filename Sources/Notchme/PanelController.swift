import AppKit
import SwiftUI
import NotchmeCore

/// State the SwiftUI views share with the PanelController.
@MainActor
final class PanelUI: ObservableObject {
    @Published var hovering = false
    @Published var geometry = NotchGeometry.current()

    private var collapseTask: Task<Void, Never>?

    func setHover(_ inside: Bool) {
        collapseTask?.cancel()
        if inside { hovering = true; return }

        collapseTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(Config.hoverCollapseDelay * 1_000_000_000))
            if !Task.isCancelled { hovering = false }
        }
    }
}

/// A non-activating panel is never key: without this the first click on a button would be lost.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Owns the NotchPanel. The window is sized to the visible content, so the transparent area never blocks clicks.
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
                try? await Task.sleep(nanoseconds: 500_000_000)
                self?.ui.geometry = NotchGeometry.current()
            }
        }
    }

    func show() {
        resize(to: ui.geometry.collapsedSize)
        panel.orderFrontRegardless()
    }

    private func resize(to size: CGSize) {
        let screen = ui.geometry.screen.frame
        panel.anchor = screen
        let frame = NSRect(x: screen.midX - size.width / 2, y: screen.maxY - size.height, width: size.width, height: size.height)

        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }
}
