import Foundation
import Testing
@testable import NotchmeCore

@Test func nearestDockEdgeWinsFromAnywhere() {
    let centers: [DockEdge: CGPoint] = [.top: CGPoint(x: 756, y: 900), .left: CGPoint(x: 60, y: 490),
                                        .right: CGPoint(x: 1452, y: 490)]
    let nearest = { (x: CGFloat, y: CGFloat) in DockEdge.nearest(to: CGPoint(x: x, y: y)) { centers[$0]! } }

    #expect(nearest(700, 700) == .top)
    #expect(nearest(300, 600) == .left)
    #expect(nearest(1200, 300) == .right)
    // Near the bottom: there is no bottom edge, the nearest of the three wins.
    #expect(nearest(700, 0) == .left)
}
