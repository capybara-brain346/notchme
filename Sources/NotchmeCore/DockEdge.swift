import Foundation

/// The screen edge the Panel is docked to. Never the bottom: other apps put their pill there.
public enum DockEdge: String, CaseIterable, Sendable {
    case top, left, right

    /// The edge of the last drop.
    public static var current: DockEdge {
        get { UserDefaults.standard.string(forKey: Config.dockEdgeKey).flatMap(DockEdge.init) ?? Config.dockEdgeDefault }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Config.dockEdgeKey) }
    }

    /// The edge whose drop zone center is nearest to `point`, at any distance.
    public static func nearest(to point: CGPoint, center: (DockEdge) -> CGPoint) -> DockEdge {
        func distance(_ edge: DockEdge) -> CGFloat { hypot(center(edge).x - point.x, center(edge).y - point.y) }

        return allCases.min { distance($0) < distance($1) } ?? Config.dockEdgeDefault
    }
}
