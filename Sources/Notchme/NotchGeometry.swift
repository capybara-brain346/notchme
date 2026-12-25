import AppKit
import NotchmeCore

/// Where the Panel sits: on the built-in display with a notch, else on the main screen; at the top on the notch (else centered),
/// or at the middle of a side edge.
struct NotchGeometry {
    var edge: DockEdge
    let screen: NSScreen
    /// nil on a screen without a notch (nothing black is drawn in the menu bar).
    let notchWidth: CGFloat?
    /// Center of the notch (else of the screen) in screen coordinates, a whole point.
    let centerX: CGFloat
    /// Height of the menu bar; 0 when it is auto-hidden on a screen without a notch.
    let menuBarHeight: CGFloat

    static func current() -> NotchGeometry {
        let edge = DockEdge.current
        let screens = NSScreen.screens
        let screen = screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? screens[0]

        guard screen.safeAreaInsets.top > 0 else {
            let height = screen.frame.maxY - screen.visibleFrame.maxY

            return NotchGeometry(edge: edge, screen: screen, notchWidth: nil, centerX: screen.frame.midX.rounded(), menuBarHeight: height)
        }

        let minX = screen.frame.minX + (screen.auxiliaryTopLeftArea?.width ?? 0)
        let maxX = screen.frame.maxX - (screen.auxiliaryTopRightArea?.width ?? 0)
        // A whole center and an even width, rounded outward: the window covers the notch, and no origin falls on a half point.
        let centerX = ((minX + maxX) / 2).rounded()
        let width = 2 * max(centerX - minX, maxX - centerX).rounded(.up)
        // The menu bar can be taller than the safe area; an auto-hidden menu bar measures 0.
        let height = max(screen.safeAreaInsets.top, screen.frame.maxY - screen.visibleFrame.maxY)

        return NotchGeometry(edge: edge, screen: screen, notchWidth: width, centerX: centerX, menuBarHeight: height)
    }

    /// Width of the window: the expanded body, or the notch with its shoulders. At a side, the strip and the body beside it.
    var canvasWidth: CGFloat {
        guard edge == .top else { return sideInset + Config.expandedWidth }

        return max(Config.expandedWidth, (notchWidth ?? 0) + 2 * Config.shoulderRadius)
    }

    /// At a side: from the screen edge to the body, past the strip and the gaps around it.
    var sideInset: CGFloat { 2 * Config.stripGap + Config.stripHeight }

    /// Room kept in place of a notch on a screen without one; never zero.
    var emptySize: CGSize { CGSize(width: notchWidth ?? 1, height: max(menuBarHeight, 1)) }

    /// Origin of the window, or of the content in it, for its size. At the top: centered on the notch, inside the screen.
    /// At a side: against the visible frame, so that a Dock there does not cover it, and centered in its height.
    func origin(for size: CGSize) -> CGPoint {
        let visible = screen.visibleFrame
        let middle = (visible.midY - size.height / 2).rounded(.down)

        switch edge {
        case .top:
            let x = (centerX - size.width / 2).rounded(.down)

            return CGPoint(x: min(max(x, screen.frame.minX), screen.frame.maxX - size.width), y: screen.frame.maxY - size.height)

        case .left:
            return CGPoint(x: visible.minX, y: middle)

        case .right:
            return CGPoint(x: visible.maxX - size.width, y: middle)
        }
    }

    /// The drop zone of an edge in screen coordinates; the top one is below the menu bar.
    func zone(_ edge: DockEdge) -> CGRect {
        let (long, short, gap) = (Config.dockZoneLength, Config.dockZoneDepth, Config.dockZoneGap)
        let visible = screen.visibleFrame

        switch edge {
        case .top:
            return CGRect(x: centerX - long / 2, y: screen.frame.maxY - menuBarHeight - gap - short, width: long, height: short)

        case .left:
            return CGRect(x: visible.minX + gap, y: visible.midY - long / 2, width: short, height: long)

        case .right:
            return CGRect(x: visible.maxX - gap - short, y: visible.midY - long / 2, width: short, height: long)
        }
    }
}
