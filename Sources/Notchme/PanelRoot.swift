import SwiftUI
import NotchmeCore

/// Root view of the Panel: the black over the notch, and below the menu bar the strip or the expanded body.
/// Reports its size so the window can match it. All space outside the shapes stays transparent.
struct PanelRoot: View {
    @ObservedObject var store: Store
    @ObservedObject var ui: PanelUI
    let onSize: (CGSize) -> Void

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
        .onChange(of: store.requests.map(\.id)) { old, _ in ui.requestsChanged(from: old, to: store.requests) }
        .onChange(of: Set(store.sessions.keys)) { _, ids in
            if let selected = ui.selected, !ids.contains(selected) { ui.selected = nil }
        }
        .onChange(of: ui.expanded) { _, isOpen in if !isOpen { ui.selected = nil } }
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
                StripView(store: store)
                    .onTapGesture { ui.setHover(.body, true) }
                    .padding(.top, Config.stripGap)
            }
        }
        // One tracked view for both: hovering the strip swaps them under a still pointer, and a swapped view may get no exit or enter.
        .contentShape(Rectangle())
        .onHover { ui.setHover(.body, $0) }
    }

    /// The curve from the side of the notch into the top of the body.
    @ViewBuilder private var shoulder: some View {
        if ui.expanded {
            Shoulder()
                .fill(Theme.background)
                .frame(width: Config.shoulderRadius, height: Config.shoulderRadius)
        }
    }

    private var expandedBody: some View {
        ExpandedView(store: store, ui: ui)
            .frame(width: Config.expandedWidth)
            .background(Theme.background)
            .clipShape(RoundedRectangle(cornerRadius: Config.expandedCornerRadius))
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
