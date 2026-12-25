import AppKit
import SwiftUI
import NotchmeCore

/// What one drag shows: a drop zone at each dock edge and a chip under the pointer. A window of its own, over the Panel and on
/// the screen of the Panel, that takes no click.
@MainActor
final class DragOverlay {
    private let model = DragModel()
    private let window = OverlayPanel()

    init() {
        let hostingView = NSHostingView(rootView: DragOverlayView(model: model))
        hostingView.sizingOptions = []
        window.contentView = hostingView
    }

    /// Shows the zones and the chip at `mouse`, in screen coordinates. Takes the geometry each time: the screen can change.
    func follow(_ mouse: CGPoint, on geometry: NotchGeometry) {
        let screen = geometry.screen.frame
        var zones: [DockEdge: CGRect] = [:]

        // AppKit counts up from the bottom left, SwiftUI down from the top left.
        for edge in DockEdge.allCases {
            let zone = geometry.zone(edge)
            zones[edge] = CGRect(x: zone.minX - screen.minX, y: screen.maxY - zone.maxY, width: zone.width, height: zone.height)
        }

        model.zones = zones
        model.nearest = DockEdge.nearest(to: mouse) { CGPoint(x: geometry.zone($0).midX, y: geometry.zone($0).midY) }
        model.chip = CGPoint(x: mouse.x - screen.minX, y: screen.maxY - mouse.y)

        if window.frame != screen { window.setFrame(screen, display: true) }
        if !window.isVisible { window.orderFrontRegardless() }
    }

    /// The chip slides to the zone nearest to `mouse` and the zones fade, then all goes. Returns the edge of that zone.
    func drop(at mouse: CGPoint, on geometry: NotchGeometry) async -> DockEdge {
        follow(mouse, on: geometry)

        let edge = model.nearest
        if let zone = model.zones[edge] { model.chip = CGPoint(x: zone.midX, y: zone.midY) }
        model.dropping = true

        try? await Task.sleep(for: .seconds(Config.springDuration))
        window.orderOut(nil)

        return edge
    }
}

private final class OverlayPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // One level over the NotchPanel.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Without this AppKit pushes a borderless window below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

@MainActor
private final class DragModel: ObservableObject {
    @Published var zones: [DockEdge: CGRect] = [:]   // in the window, from its top left
    @Published var chip = CGPoint.zero
    @Published var nearest = Config.dockEdgeDefault
    @Published var dropping = false
}

private struct DragOverlayView: View {
    @ObservedObject var model: DragModel

    var body: some View {
        ZStack {
            ForEach(DockEdge.allCases, id: \.self) { edge in
                if let zone = model.zones[edge] {
                    RoundedRectangle(cornerRadius: Config.dockZoneCornerRadius)
                        .fill(Theme.dockZone)
                        .opacity(model.dropping ? 0 : model.nearest == edge ? 1 : Config.dockZoneIdleOpacity)
                        .frame(width: zone.width, height: zone.height)
                        .position(x: zone.midX, y: zone.midY)
                }
            }

            chip.position(model.chip)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        // Only the drop moves with the spring: before it, the chip is under the pointer.
        .motion(model.dropping)
    }

    private var chip: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .frame(width: Config.dragChipIconSize, height: Config.dragChipIconSize)
            .frame(width: Config.dragChipSize, height: Config.dragChipSize)
            .background(Theme.background, in: Circle())
            .overlay { Circle().strokeBorder(Theme.stripBorder) }
    }
}
