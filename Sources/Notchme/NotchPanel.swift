import AppKit

/// Borderless panel that never takes focus, except while the user clicks into a text field ("Other" answer).
final class NotchPanel: NSPanel {
    private var allowsKey = false

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    /// Every frame is pinned to the top of the screen, at the x this gives for its size.
    var geometry: NotchGeometry?

    /// The hosting view resizes the window from its old origin; pin each size again.
    override func setFrame(_ r: NSRect, display: Bool) {
        guard let geometry else { return super.setFrame(r, display: display) }

        super.setFrame(NSRect(origin: geometry.origin(for: r.size), size: r.size), display: display)
    }

    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }

    /// Without this AppKit pushes a borderless window below the menu bar after wake or display changes.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow, clickIsInTextInput(event) {
            allowsKey = true
            makeKey()
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        allowsKey = false
        super.resignKey()
    }

    private func clickIsInTextInput(_ event: NSEvent) -> Bool {
        var view = contentView?.hitTest(event.locationInWindow)

        while let v = view {
            if let f = v as? NSTextField, f.isEditable { return true }
            if let t = v as? NSTextView, t.isEditable { return true }
            view = v.superview
        }
        return false
    }
}
