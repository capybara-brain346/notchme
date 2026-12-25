import SwiftUI
import NotchmeCore

/// Root view of the Panel. At the top: the black over the notch, and below the menu bar the strip or the expanded body.
/// At a side edge: the strip, and beside it the expanded body.
/// The window is larger than that and does not change size, so the content can animate inside it: all space outside the shapes
/// stays transparent. Reports the content size, to find a pointer that the content moved away from.
struct PanelRoot: View {
    @ObservedObject var store: Store
    @ObservedObject var ui: PanelUI
    let onSize: (CGSize) -> Void
    /// Called on each move of a drag.
    let onDrag: () -> Void
    @LocalState private var stripSize = CGSize.zero

    private var geometry: NotchGeometry { ui.geometry }

    var body: some View {
        parts
            .fixedSize()
            // Not a PreferenceKey: with this tree a preference stayed at .zero.
            .onGeometryChange(for: CGSize.self, of: \.size) { onSize($0) }
            // Buttons, text fields and selectable text keep their own drags. Hidden, not removed: the gesture lives on this view.
            .gesture(DragGesture(minimumDistance: Config.dragMinDistance).onChanged { _ in onDrag() })
            .opacity(ui.dragging ? 0 : 1)
            // One spring for the content and the black behind it: each change of height or shape, on a view that stays.
            .motion(ui.expanded)
            .motion(ui.selected)
            .motion(store.requests.map(\.id))
            .motion(Set(store.sessions.keys))
            .motion(ui.selected.flatMap { store.sessions[$0]?.result })
            .onChange(of: store.requests.map(\.id)) { old, _ in ui.requestsChanged(from: old, to: store.requests) }
            .onChange(of: Set(store.sessions.keys)) { _, ids in
                if let selected = ui.selected, !ids.contains(selected) { ui.selected = nil }
            }
            .foregroundStyle(Theme.text)
            .environment(\.colorScheme, .dark)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    private var alignment: Alignment {
        switch geometry.edge {
        case .top: .top
        case .left: .leading
        case .right: .trailing
        }
    }

    private var parts: some View {
        // At the top all parts share one center, the notch.
        VStack(spacing: 0) {
            if geometry.edge == .top { notch }

            lower
        }
    }

    /// The black over the hardware notch; clear space on a screen without one.
    @ViewBuilder private var notch: some View {
        if let width = geometry.notchWidth {
            let radius = ui.expanded ? 0 : Config.collapsedCornerRadius

            UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius)
                .fill(Theme.background)
                .frame(width: width, height: geometry.menuBarHeight)
                .contentShape(Rectangle())
                .onHover { ui.setHover(.notch, $0) }
                .onTapGesture { ui.setHover(.notch, true) }
                .overlay(alignment: .bottomLeading) { shoulder.offset(x: -Config.shoulderRadius) }
                .overlay(alignment: .bottomTrailing) { shoulder.scaleEffect(x: -1).offset(x: Config.shoulderRadius) }
        } else {
            Color.clear.frame(width: geometry.emptySize.width, height: geometry.emptySize.height)
        }
    }

    /// The strip and the expanded body: one below the notch, or both at a side edge, centered on one line.
    /// One view for every edge: a drop must not create the body again, with an empty answer.
    private var lower: some View {
        ZStack(alignment: alignment) {
            // At a side the strip stays, also with no sessions: something to drag.
            if geometry.edge != .top || (!ui.expanded && !store.sessions.isEmpty) {
                strip
                    .padding(stripSide, Config.stripGap)
                    .transition(.opacity.combined(with: .scale(scale: Config.stripFadeScale, anchor: .top)))
            }

            if ui.expanded {
                // Beside the strip at a side. Not padding: it would be inside the transition, which paints the body black.
                expandedBody
                    .alignmentGuide(.leading) { _ in -geometry.sideInset }
                    .alignmentGuide(.trailing) { $0.width + geometry.sideInset }
            }
        }
        // A constant width: in a stack that narrows, the part that leaves would slide sideways.
        .frame(width: geometry.canvasWidth, alignment: alignment)
        // One tracked view for all: hovering the strip swaps them under a still pointer, and a swapped view may get no exit or enter.
        // At a side it also covers the gap, so the gap does not close the Panel.
        // Not onHover: it ignores contentShape and tracks the whole frame, far wider than the strip.
        .onContinuousHover { phase in
            if case .active(let point) = phase {
                ui.setHover(.body, hovers(point.x))
            } else {
                ui.setHover(.body, false)
            }
        }
    }

    private var stripSide: Edge.Set {
        switch geometry.edge {
        case .top: .top
        case .left: .leading
        case .right: .trailing
        }
    }

    /// Whether `x` is over the strip or the open body: around the notch at the top, from the screen edge at a side.
    private func hovers(_ x: CGFloat) -> Bool {
        let width = geometry.canvasWidth
        let sideWidth = ui.expanded ? width : Config.stripGap + Config.stripHeight

        switch geometry.edge {
        case .top: return abs(x - width / 2) <= (ui.expanded ? Config.expandedWidth : stripSize.width) / 2
        case .left: return x <= sideWidth
        case .right: return width - x <= sideWidth
        }
    }

    private var strip: some View {
        StripView(store: store, vertical: geometry.edge != .top)
            .onGeometryChange(for: CGSize.self, of: \.size) { stripSize = $0 }
            .onTapGesture { ui.setHover(.body, true) }
    }

    /// The curve from the side of the notch into the top of the body. It grows out of the corner between them.
    private var shoulder: some View {
        let size = ui.expanded ? Config.shoulderRadius : 0

        return Shoulder()
            .fill(Theme.background)
            .frame(width: size, height: size)
            .frame(width: Config.shoulderRadius, height: Config.shoulderRadius, alignment: .bottomTrailing)
    }

    private var expandedBody: some View {
        let edge = geometry.edge
        let neck = edge == .top ? (geometry.notchWidth ?? 0) + 2 * Config.shoulderRadius : stripSize.height

        return ExpandedView(store: store, ui: ui)
            .environmentObject(ui)
            .frame(width: Config.expandedWidth)
            .transition(.modifier(active: Grow(progress: 0, neck: neck, edge: edge),
                                  identity: Grow(progress: 1, neck: neck, edge: edge)))
    }
}

/// Open and close: the body grows out of the notch, or out of the strip at a side. The content keeps its full layout, only
/// the clip moves. Draws the black too, so that only the content fades.
private struct Grow: ViewModifier {
    let progress: CGFloat
    let neck: CGFloat
    let edge: DockEdge

    func body(content: Content) -> some View {
        content
            .opacity(progress)
            .background(Theme.background)
            .clipShape(GrowShape(progress: progress, neck: neck, edge: edge))
            // A closing body takes no click and no hover.
            .allowsHitTesting(progress == 1)
    }
}

/// At the top, a top centered rounded rect: `neck` wide and flat at 0, the whole rect at 1.
/// At a side, the same turned: from the side that faces the strip, `neck` high.
private struct GrowShape: Shape {
    var progress: CGFloat
    let neck: CGFloat
    let edge: DockEdge

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in r: CGRect) -> Path {
        // The spring overshoots.
        let p = min(max(progress, 0), 1)

        guard edge == .top else {
            let start = min(neck, r.height)
            let size = CGSize(width: r.width * p, height: start + (r.height - start) * p)
            let origin = CGPoint(x: edge == .left ? r.minX : r.maxX - size.width, y: r.midY - size.height / 2)

            return RoundedRectangle(cornerRadius: Config.expandedCornerRadius).path(in: CGRect(origin: origin, size: size))
        }

        let width = neck + (r.width - neck) * p
        let rect = CGRect(x: r.midX - width / 2, y: r.minY, width: width, height: r.height * p)
        // Square at the start, where the top corners meet the shoulders.
        let top = Config.expandedCornerRadius * p
        let bottom = Config.expandedCornerRadius

        return UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                      bottomTrailingRadius: bottom, topTrailingRadius: top).path(in: rect)
    }
}

/// A square minus the quarter circle around its top left corner.
private struct Shoulder: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            let corner = CGPoint(x: r.maxX, y: r.maxY)

            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addArc(tangent1End: corner, tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: r.width)
            p.addLine(to: corner)
            p.closeSubpath()
        }
    }
}
