import SwiftUI
import NotchmeCore

struct SizeKey: PreferenceKey {
    static let defaultValue = CGSize.zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

/// Root view of the Panel: collapsed or expanded black shape. Reports its size so the window can match it.
struct PanelRoot: View {
    @ObservedObject var store: Store
    @ObservedObject var ui: PanelUI
    let onSize: (CGSize) -> Void

    /// Auto-expand while any request is pending; collapse when none is left and the pointer is away.
    private var expanded: Bool { ui.hovering || !store.requests.isEmpty }

    var body: some View {
        Group {
            if expanded {
                ExpandedView(store: store, geometry: ui.geometry)
            } else {
                CollapsedView(store: store, geometry: ui.geometry)
                    .contentShape(Rectangle())
                    .onTapGesture { ui.setHover(true) }
            }
        }
        .background(Color.black)
        .clipShape(UnevenRoundedRectangle(
            bottomLeadingRadius: expanded ? Config.expandedCornerRadius : Config.collapsedCornerRadius,
            bottomTrailingRadius: expanded ? Config.expandedCornerRadius : Config.collapsedCornerRadius
        ))
        .background(GeometryReader { Color.clear.preference(key: SizeKey.self, value: $0.size) })
        .onPreferenceChange(SizeKey.self) { onSize($0) }
        .onHover { ui.setHover($0) }
        .onChange(of: expanded) { _, isOpen in if isOpen { store.clearDoneBadge() } }
        .environment(\.colorScheme, .dark)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
