import AppKit
import NotchmeCore

/// Where the Panel sits: on the notch of the built-in display, else top center of the main screen.
struct NotchGeometry {
    let screen: NSScreen
    /// nil on a screen without a notch (nothing black is drawn in the menu bar).
    let notchWidth: CGFloat?
    /// Center of the notch (else of the screen) in screen coordinates, a whole point.
    let centerX: CGFloat
    /// Height of the menu bar; 0 when it is auto-hidden on a screen without a notch.
    let menuBarHeight: CGFloat

    static func current() -> NotchGeometry {
        let screens = NSScreen.screens
        let screen = screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? screens[0]

        guard screen.safeAreaInsets.top > 0 else {
            let height = screen.frame.maxY - screen.visibleFrame.maxY

            return NotchGeometry(screen: screen, notchWidth: nil, centerX: screen.frame.midX.rounded(), menuBarHeight: height)
        }

        let minX = screen.frame.minX + (screen.auxiliaryTopLeftArea?.width ?? 0)
        let maxX = screen.frame.maxX - (screen.auxiliaryTopRightArea?.width ?? 0)
        // A whole center and an even width, rounded outward: the window covers the notch, and no origin falls on a half point.
        let centerX = ((minX + maxX) / 2).rounded()
        let width = 2 * max(centerX - minX, maxX - centerX).rounded(.up)
        // The menu bar can be taller than the safe area; an auto-hidden menu bar measures 0.
        let height = max(screen.safeAreaInsets.top, screen.frame.maxY - screen.visibleFrame.maxY)

        return NotchGeometry(screen: screen, notchWidth: width, centerX: centerX, menuBarHeight: height)
    }

    /// Width of the window: the expanded body, or the notch with its shoulders.
    var canvasWidth: CGFloat { max(Config.expandedWidth, (notchWidth ?? 0) + 2 * Config.shoulderRadius) }

    /// Room kept in place of a notch on a screen without one; never zero.
    var emptySize: CGSize { CGSize(width: notchWidth ?? 1, height: max(menuBarHeight, 1)) }

    /// Origin of the window, or of the content in it, for its size: centered on the notch, inside the screen.
    func origin(for size: CGSize) -> CGPoint {
        let x = (centerX - size.width / 2).rounded(.down)

        return CGPoint(x: min(max(x, screen.frame.minX), screen.frame.maxX - size.width), y: screen.frame.maxY - size.height)
    }
}
