import AppKit
import NotchmeCore

/// Where the Panel sits: under the notch of the built-in display, else top center of the main screen.
struct NotchGeometry {
    let screen: NSScreen
    /// nil on a screen without a notch (the Panel is a pill).
    let notchWidth: CGFloat?
    let notchHeight: CGFloat

    static func current() -> NotchGeometry {
        let screens = NSScreen.screens
        let screen = screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? screens[0]

        if screen.safeAreaInsets.top > 0 {
            let left = screen.auxiliaryTopLeftArea?.width ?? 0
            let right = screen.auxiliaryTopRightArea?.width ?? 0
            return NotchGeometry(screen: screen, notchWidth: screen.frame.width - left - right, notchHeight: screen.safeAreaInsets.top)
        }
        return NotchGeometry(screen: screen, notchWidth: nil, notchHeight: 0)
    }

    var collapsedSize: CGSize {
        guard let w = notchWidth else { return CGSize(width: Config.pillWidth, height: Config.collapsedHeight) }

        return CGSize(width: w + 2 * Config.collapsedSideWidth, height: max(notchHeight, Config.collapsedHeight))
    }
}
