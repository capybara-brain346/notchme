import SwiftUI
import NotchmeCore

/// Root view of the Panel: the black over the notch, and below the menu bar the strip or the expanded body.
/// The window is larger than that and does not change size, so the content can animate inside it: all space outside the shapes
/// stays transparent. Reports the content size, to find a pointer that the content moved away from.
struct PanelRoot: View {
    @ObservedObject var store: Store
    @ObservedObject var ui: PanelUI
    let onSize: (CGSize) -> Void
    @LocalState private var stripWidth: CGFloat = 0

    private var geometry: NotchGeometry { ui.geometry }

    var body: some View {
        // All parts share one center, the notch.
        VStack(spacing: 0) {
            notch

            lower
        }
        .fixedSize()
        // Not a PreferenceKey: with this tree a preference stayed at .zero.
        .onGeometryChange(for: CGSize.self, of: \.size) { onSize($0) }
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    private var lower: some View {
        ZStack(alignment: .top) {
            if ui.expanded {
                expandedBody
            } else if !store.sessions.isEmpty {
                strip
            }
        }
        // A constant width: in a stack that narrows, the part that leaves would slide sideways.
        .frame(width: geometry.canvasWidth, alignment: .top)
        // One tracked view for both: hovering the strip swaps them under a still pointer, and a swapped view may get no exit or enter.
        // Not onHover: it ignores contentShape and tracks the whole frame, far wider than the strip.
        .onContinuousHover { phase in
            if case .active(let point) = phase {
                ui.setHover(.body, abs(point.x - geometry.canvasWidth / 2) <= hoverWidth / 2)
            } else {
                ui.setHover(.body, false)
            }
        }
    }

    /// Width of the hover area below the notch, centered on it.
    private var hoverWidth: CGFloat { ui.expanded ? Config.expandedWidth : stripWidth }

    private var strip: some View {
        StripView(store: store)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { stripWidth = $0 }
            .onTapGesture { ui.setHover(.body, true) }
            .padding(.top, Config.stripGap)
            .transition(.opacity.combined(with: .scale(scale: Config.stripFadeScale, anchor: .top)))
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
        let neck = (geometry.notchWidth ?? 0) + 2 * Config.shoulderRadius

        return ExpandedView(store: store, ui: ui)
            .environmentObject(ui)
            .frame(width: Config.expandedWidth)
            .transition(.modifier(active: Grow(progress: 0, neck: neck), identity: Grow(progress: 1, neck: neck)))
    }
}

/// Open and close: the body grows out of the notch. The content keeps its full layout, only the clip moves.
/// Draws the black too, so that only the content fades.
private struct Grow: ViewModifier {
    let progress: CGFloat
    let neck: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(progress)
            .background(Theme.background)
            .clipShape(GrowShape(progress: progress, neck: neck))
            // A closing body takes no click and no hover.
            .allowsHitTesting(progress == 1)
    }
}

/// A top centered rounded rect: `neck` wide and flat at 0, the whole rect at 1.
private struct GrowShape: Shape {
    var progress: CGFloat
    let neck: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in r: CGRect) -> Path {
        // The spring overshoots.
        let p = min(max(progress, 0), 1)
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
